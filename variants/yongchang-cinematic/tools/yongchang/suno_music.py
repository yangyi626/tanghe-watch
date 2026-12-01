"""OpenAI Next Suno client: submit once, resume polling, download every clip."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
from urllib.error import URLError
from urllib.parse import quote, urlsplit
from urllib.request import Request, urlopen

BASE_URL = "https://api.openai-next.com/suno-music"
POLL_SECONDS = 10


class MusicError(RuntimeError):
    pass


def timestamp():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def write_json(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=".suno-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(data, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def request_json(method, route, key, payload=None):
    body = None if payload is None else json.dumps(payload).encode("utf-8")
    request = Request(BASE_URL + route, data=body, method=method, headers={
        "Authorization": "Bearer " + key,
        "Content-Type": "application/json",
    })
    try:
        with urlopen(request, timeout=45) as response:
            result = json.load(response)
    except (URLError, OSError, ValueError) as exc:
        # Do not echo provider bodies, credentials, or signed media URLs.
        raise MusicError("Provider request failed; inspect the saved job before retrying.") from exc
    if not isinstance(result, dict):
        raise MusicError("Provider returned an invalid JSON object.")
    return result


def music_request(prompt):
    if not prompt.strip():
        raise MusicError("The music description is empty.")
    return {"model": "suno-v6", "input_type": "10",
            "gpt_description_prompt": prompt.strip(), "mv": "chirp-v6"}


def request_json_curl(method, route, key, payload=None):
    # Provider's edge rejects Python urllib (HTTP 403/1010). curl uses the
    # same API contract; credentials travel through stdin, never argv/files.
    if not key or any(character in key for character in "\r\n"):
        raise MusicError("Invalid API credential.")
    command = ["curl", "--silent", "--show-error", "--max-time", "45",
               "--request", method, "--header", "@-", "--write-out", "\n%{http_code}",
               BASE_URL + route]
    if payload is not None:
        command.extend(["--data-binary", json.dumps(payload, ensure_ascii=False)])
    try:
        response = subprocess.run(command, input="Authorization: Bearer " + key
                                  + "\nContent-Type: application/json\n",
                                  text=True, capture_output=True, check=False)
    except OSError as exc:
        raise MusicError("curl is unavailable; install it or use --http-client urllib.") from exc
    if response.returncode:
        raise MusicError("Provider transport failed; inspect the saved job before retrying.")
    body, separator, status = response.stdout.rpartition("\n")
    if not separator or not status.isdigit():
        raise MusicError("Provider transport returned no HTTP status.")
    if not 200 <= int(status) < 300:
        raise MusicError("Provider returned HTTP " + status + "; no automatic retry was made.")
    try:
        result = json.loads(body)
    except ValueError as exc:
        raise MusicError("Provider returned invalid JSON; inspect the saved job before retrying.") from exc
    if not isinstance(result, dict):
        raise MusicError("Provider returned an invalid JSON object.")
    return result


def submit(prompt, job_path, key):
    if not key:
        raise MusicError("Set OPENAI_NEXT_API_KEY before submitting.")
    payload = music_request(prompt)
    job_path = Path(job_path)
    job_path.parent.mkdir(parents=True, exist_ok=True)
    job = {"provider": "OpenAI Next / Suno", "request": payload,
           "status": "submission_pending", "submitted_at": timestamp()}
    try:
        # Reserve before sending: an interrupted POST must never be sent twice.
        with job_path.open("x", encoding="utf-8") as stream:
            json.dump(job, stream, ensure_ascii=False, indent=2)
            stream.flush()
            os.fsync(stream.fileno())
    except FileExistsError as exc:
        raise MusicError("Job file exists. Use fetch; do not submit it again.") from exc
    try:
        result = request_json("POST", "/submit/music", key, payload)
        task_id = result.get("data")
        if isinstance(task_id, bool) or not isinstance(task_id, (str, int)) or not str(task_id).strip():
            raise MusicError("No task ID returned; reconcile this submission with the provider.")
        job.update(task_id=str(task_id), status="submitted")
    except MusicError:
        job["status"] = "submission_unknown"
        write_json(job_path, job)
        raise
    write_json(job_path, job)
    return job


def audio_extension(url, mime):
    extension = Path(urlsplit(url).path).suffix.lower()
    if extension in {".m4a", ".mp3", ".wav", ".ogg", ".aac", ".flac", ".webm"}:
        return extension
    return {"audio/mpeg": ".mp3", "audio/wav": ".wav", "audio/ogg": ".ogg",
            "audio/flac": ".flac", "audio/webm": ".webm",
            "audio/aac": ".aac"}.get(mime, ".m4a")


def download_audio_curl(url, destination):
    if not isinstance(url, str) or urlsplit(url).scheme != "https" or any(c in url for c in "\r\n"):
        raise MusicError("Clip has no valid HTTPS audio URL.")
    destination = Path(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".part")
    # Media URLs are transient; send via stdin and never forward the API key.
    config = 'url = "' + url.replace("\\", "\\\\").replace('"', '\\"') + '"\n'
    command = ["curl", "--silent", "--show-error", "--fail", "--location",
               "--proto", "=https", "--proto-redir", "=https", "--max-redirs", "5",
               "--max-time", "60", "--max-filesize", str(200 * 1024 * 1024),
               "--output", str(temporary), "--write-out", "%{http_code}\n%{content_type}",
               "--config", "-"]
    try:
        result = subprocess.run(command, input=config, text=True, capture_output=True, check=False)
        status, separator, mime = result.stdout.strip().partition("\n")
        if result.returncode or not status.isdigit() or not 200 <= int(status) < 300:
            raise MusicError("Audio download failed. Resume with fetch; do not submit again.")
        mime = mime.split(";")[0].lower()
        if mime.startswith("text/") or mime in {"application/json", "application/xml"}:
            raise MusicError("Clip URL returned a document instead of audio.")
        size = temporary.stat().st_size
        if not size or size > 200 * 1024 * 1024:
            raise MusicError("Clip download is empty or exceeds the 200 MiB limit.")
        target = destination.with_suffix(audio_extension(url, mime))
        digest = hashlib.sha256()
        with temporary.open("rb") as stream:
            while chunk := stream.read(65536):
                digest.update(chunk)
        os.replace(temporary, target)
        return {"path": str(target.resolve()), "sha256": digest.hexdigest(), "bytes": size}
    except OSError as exc:
        raise MusicError("Audio download failed. Resume with fetch; do not submit again.") from exc
    finally:
        temporary.unlink(missing_ok=True)


def download_audio(url, destination):
    if not isinstance(url, str) or urlsplit(url).scheme != "https":
        raise MusicError("Clip has no HTTPS audio URL.")
    destination = Path(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".part")
    try:
        # CDN requests intentionally carry no provider Authorization header.
        with urlopen(Request(url), timeout=60) as response:
            mime = response.headers.get("Content-Type", "").split(";")[0].lower()
            if mime.startswith("text/") or mime in {"application/json", "application/xml"}:
                raise MusicError("Clip URL returned a document instead of audio.")
            target = destination.with_suffix(audio_extension(url, mime))
            digest = hashlib.sha256()
            size = 0
            with temporary.open("wb") as stream:
                while chunk := response.read(65536):
                    size += len(chunk)
                    if size > 200 * 1024 * 1024:
                        raise MusicError("Clip exceeds the 200 MiB download limit.")
                    digest.update(chunk)
                    stream.write(chunk)
            if not size:
                raise MusicError("Clip download was empty.")
            os.replace(temporary, target)
        return {"path": str(target.resolve()), "sha256": digest.hexdigest(), "bytes": size}
    except (URLError, OSError) as exc:
        raise MusicError("Audio download failed. Resume with fetch; do not submit again.") from exc
    finally:
        temporary.unlink(missing_ok=True)


def fetch(job_path, key, output, wait=False, timeout=600):
    if not key:
        raise MusicError("Set OPENAI_NEXT_API_KEY before fetching.")
    job_path = Path(job_path)
    job = json.loads(job_path.read_text(encoding="utf-8"))
    task_id = job.get("task_id")
    if not task_id:
        raise MusicError("No task ID saved. Reconcile the original submission with the provider.")
    if job.get("status") == "downloaded" and job.get("files") and all(
        Path(item["path"]).is_file()
        and hashlib.sha256(Path(item["path"]).read_bytes()).hexdigest() == item["sha256"]
        for item in job["files"]
    ):
        return job
    deadline = time.monotonic() + timeout
    while True:
        result = request_json("GET", "/fetch/" + quote(str(task_id), safe=""), key)
        data = result.get("data")
        if not isinstance(data, dict) or not isinstance(data.get("status"), str):
            raise MusicError("Fetch response has no data.status.")
        status = data["status"].upper()
        job.update(status=status, checked_at=timestamp())
        write_json(job_path, job)
        print(json.dumps({"task_id": task_id, "status": status}), flush=True)
        if status == "SUCCESS":
            details = data.get("data")
            clips = details.get("clips") if isinstance(details, dict) else None
            if not isinstance(clips, list) or not clips:
                raise MusicError("SUCCESS response has no data.data.clips.")
            run_dir = Path(output) / hashlib.sha256(str(task_id).encode()).hexdigest()[:12]
            files = []
            for index, clip in enumerate(clips, 1):
                if not isinstance(clip, dict):
                    raise MusicError("Invalid clip; resume with fetch after checking the provider.")
                files.append(download_audio(clip.get("audio_url"), run_dir / f"clip_{index:02d}"))
            job.update(status="downloaded", files=files, downloaded_at=timestamp())
            # Provenance contains prompts and hashes, never keys or signed URLs.
            manifest = {**job, "files": [{**item, "path": Path(item["path"]).name} for item in files]}
            write_json(run_dir / "provenance.json", manifest)
            write_json(job_path, job)
            return job
        if status in {"FAILED", "FAILURE", "ERROR", "CANCELED", "CANCELLED"}:
            raise MusicError("Provider task ended with " + status + "; no resubmission was made.")
        if not wait:
            return job
        if time.monotonic() + POLL_SECONDS > deadline:
            raise MusicError("Polling timed out. Resume the same job with fetch.")
        time.sleep(POLL_SECONDS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("submit", help="Submit exactly once; no automatic retries")
    create.add_argument("--prompt-file", type=Path, required=True)
    create.add_argument("--job", type=Path)
    create.add_argument("--dry-run", action="store_true")
    poll = commands.add_parser("fetch", help="Resume an existing job and download all clips")
    poll.add_argument("--job", type=Path, required=True)
    poll.add_argument("--output", type=Path, default=Path("assets/yongchang/music"))
    poll.add_argument("--wait", action="store_true")
    poll.add_argument("--timeout", type=int, default=600)
    for command in (create, poll):
        command.add_argument("--http-client", choices=("curl", "urllib"), default="curl",
                             help="API transport (default: curl; urllib may be rejected by provider)")
    args = parser.parse_args()
    global request_json, download_audio
    if args.http_client == "curl":
        request_json = request_json_curl
        download_audio = download_audio_curl
    try:
        key = os.environ.get("OPENAI_NEXT_API_KEY", "").strip()
        if args.command == "submit":
            prompt = args.prompt_file.read_text(encoding="utf-8")
            if args.dry_run:
                result = {"endpoint": BASE_URL + "/submit/music", "body": music_request(prompt)}
            else:
                if not args.job:
                    parser.error("submit requires --job (or --dry-run)")
                result = submit(prompt, args.job, key)
        else:
            if args.timeout < POLL_SECONDS:
                parser.error("--timeout must be at least 10 seconds")
            result = fetch(args.job, key, args.output, args.wait, args.timeout)
        print(json.dumps(result, ensure_ascii=False, indent=2))
    except (MusicError, OSError, ValueError) as exc:
        parser.exit(1, f"Suno: {exc}\n")


if __name__ == "__main__":
    main()
