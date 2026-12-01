#!/usr/bin/env python3
"""Render and cache the game's Chinese dialogue. Playback is entirely offline.

Install edge-tts in a tools environment. Original MP3 responses and the optional
job ledger may be kept outside the repository; only prepared OGG/manifest ship.
"""
from __future__ import annotations

import argparse
import asyncio
import hashlib
import importlib.metadata
import json
from pathlib import Path
import re
import subprocess
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[1]
CAST = {
    "汤和": ("zh-CN-YunxiNeural", "-10%", "-8Hz"),
    "朱元璋": ("zh-CN-YunyangNeural", "-14%", "-10Hz"),
    "王福": ("zh-CN-YunxiNeural", "-17%", "-17Hz"),
    "陈大": ("zh-CN-YunyangNeural", "-8%", "-2Hz"),
    "宦官小李": ("zh-CN-YunxiaNeural", "-4%", "+0Hz"),
    "老将李文忠": ("zh-CN-YunxiNeural", "-18%", "-14Hz"),
    "李文忠": ("zh-CN-YunxiNeural", "-18%", "-14Hz"),
    "亲兵队长": ("zh-CN-YunjianNeural", "-10%", "-4Hz"),
    "老婆婆": ("zh-CN-XiaoxiaoNeural", "-16%", "-14Hz"),
    "孩子": ("zh-CN-XiaoyiNeural", "-7%", "+3Hz"),
    "传令兵": ("zh-CN-YunjianNeural", "-5%", "+0Hz"),
    "使者": ("zh-CN-YunyangNeural", "-10%", "+0Hz"),
    "阿成": ("zh-CN-YunxiNeural", "-4%", "+0Hz"),
    "年轻士兵": ("zh-CN-YunxiaNeural", "-8%", "+0Hz"),
    "值守士兵": ("zh-CN-YunjianNeural", "-10%", "+0Hz"),
    "王福的儿子": ("zh-CN-YunxiaNeural", "-10%", "+0Hz"),
}


def identity(speaker: str, text: str) -> str:
    return hashlib.sha256((speaker + "\n" + text).encode()).hexdigest()[:24]


def dialogue() -> list[dict]:
    lines: dict[str, dict] = {}

    def visit(value, speaker=""):
        if isinstance(value, list):
            for entry in value:
                visit(entry, speaker)
            return
        if not isinstance(value, dict):
            return
        speaker = value.get("speaker", speaker)
        if not speaker and value.get("kind") == "npc" and value.get("label") in CAST:
            speaker = value["label"]
        if speaker in CAST and value.get("text"):
            text = value["text"]
            quoted = re.findall(r"[“「](.*?)[”」]", text, flags=re.S)
            spoken = value["voice_text"] if "voice_text" in value else " ".join(quoted) or text
            if text.startswith(speaker + "没有") and not quoted:
                spoken = ""
            if spoken:
                key = identity(speaker, text)
                lines[key] = {"id": key, "speaker": speaker, "text": text, "spokenText": spoken}
        if speaker in CAST and value.get("reply"):
            visit({"speaker": speaker, "text": value["reply"]})
        if value.get("probe"):
            visit({"speaker": "汤和", "text": value["probe"]})
        for key, nested in value.items():
            if isinstance(nested, (dict, list)):
                visit(nested, speaker if key == "variants" else "")

    for file in sorted((ROOT / "data/acts").glob("*.json")):
        visit(json.loads(file.read_text()))
    visit(json.loads((ROOT / "data/story.json").read_text()))
    # Combat phrases are emitted only by the corresponding real gameplay event.
    for speaker, text in [
        ("汤和", "先撤人！挡板后有人，接他下去。"),
        ("阿成", "将军，侧面交给我们！"),
        ("王福", "将军，挡板补上了！"),
        ("传令兵", "援军到了！挡板补上了！"),
        ("汤和", "站稳。再撑这一阵。"),
        ("汤和", "海上的船退了。让他们回家吧。"),
    ]:
        visit({"speaker": speaker, "text": text})
    return sorted(lines.values(), key=lambda line: line["id"])


def probe(path: Path) -> float:
    result = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "json", str(path)],
        text=True, capture_output=True,
    )
    if result.returncode:
        return 0.0
    try:
        return float(json.loads(result.stdout)["format"]["duration"])
    except (ValueError, KeyError):
        return 0.0


def atomic_json(path: Path, data: dict):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    temporary.replace(path)


def timing(path: Path) -> dict:
    result = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration,start_time", "-of", "json", str(path)],
        text=True, capture_output=True, check=True,
    )
    container = json.loads(result.stdout)["format"]
    # Godot's Vorbis length is the final timestamp; retain the container offset.
    return {"duration": float(container["duration"]), "startTime": float(container.get("start_time", 0))}


def refresh_timing(output: Path):
    path = output / "manifest.json"
    manifest = json.loads(path.read_text())
    for clip in manifest["clips"].values():
        audio = ROOT / clip["file"].removeprefix("res://")
        if hashlib.sha256(audio.read_bytes()).hexdigest() != clip["sha256"]:
            raise SystemExit("Changed voice asset requires review: " + clip["id"])
        clip.update(timing(audio))
    manifest["timingRefreshedAt"] = datetime.now(timezone.utc).isoformat()
    atomic_json(path, manifest)
    print("Refreshed container timing for", len(manifest["clips"]), "existing clips; no synthesis requests.")


async def main(args):
    import edge_tts

    output = args.output.resolve()
    cache = args.cache.resolve()
    output.mkdir(parents=True, exist_ok=True)
    cache.mkdir(parents=True, exist_ok=True)
    lines = dialogue()
    previous_manifest = json.loads((output / "manifest.json").read_text()) if (output / "manifest.json").exists() else {}
    if args.speakers:
        lines = [line for line in lines if line["speaker"] in args.speakers.split(",")]
    ledger = {"startedAt": datetime.now(timezone.utc).isoformat(), "service": "Microsoft Edge read-aloud via edge-tts", "jobs": {}}
    manifest = {"schema": 1, "service": ledger["service"], "toolVersion": importlib.metadata.version("edge-tts"), "speakers": list(CAST), "clips": {}}
    semaphore = asyncio.Semaphore(args.concurrency)
    cache_locks: dict[str, asyncio.Lock] = {}

    def record():
        if args.ledger:
            atomic_json(args.ledger, ledger)

    async def render(line):
        voice, rate, pitch = CAST[line["speaker"]]
        key = line["id"]
        cache_key = hashlib.sha256((voice + rate + pitch + line["spokenText"]).encode()).hexdigest()
        raw = cache / (cache_key + ".mp3")
        target = output / (key + ".ogg")
        job = {"speaker": line["speaker"], "textSha256": hashlib.sha256(line["text"].encode()).hexdigest(), "voice": voice, "rate": rate, "pitch": pitch, "rawCache": str(raw), "status": "pending"}
        ledger["jobs"][key] = job
        record()
        async with semaphore:
            try:
                old = previous_manifest.get("clips", {}).get(key, {})
                if target.exists() and all(old.get(field) == value for field, value in [("voice", voice), ("rate", rate), ("pitch", pitch), ("spokenText", line["spokenText"])]) and hashlib.sha256(target.read_bytes()).hexdigest() == old.get("sha256"):
                    manifest["clips"][key] = {**old, **timing(target)}
                    job["status"] = "complete"; job["reusedOutput"] = True; job["audioSha256"] = old["sha256"]; record()
                    print("CACHED VOICE", len(manifest["clips"]), "/", len(lines), key, flush=True)
                    return
                async with cache_locks.setdefault(cache_key, asyncio.Lock()):
                    if not raw.exists() or probe(raw) < 0.2:
                        job["status"] = "synthesizing"; record()
                        temporary = raw.with_suffix(".pending.mp3")
                        await edge_tts.Communicate(line["spokenText"], voice=voice, rate=rate, pitch=pitch).save(str(temporary))
                        if probe(temporary) < 0.2:
                            raise RuntimeError("Service returned no decodable voice")
                        temporary.replace(raw)
                job["status"] = "converting"; record()
                temporary = target.with_suffix(".pending.ogg")
                conversion = await asyncio.create_subprocess_exec(
                    "ffmpeg", "-y", "-v", "error", "-i", str(raw), "-af", "loudnorm=I=-20:TP=-2:LRA=9", "-ar", "24000", "-ac", "1", "-c:a", "libvorbis", "-q:a", "3", str(temporary),
                    stdout=asyncio.subprocess.DEVNULL, stderr=asyncio.subprocess.PIPE,
                )
                _, stderr = await conversion.communicate()
                if conversion.returncode or probe(temporary) < 0.2:
                    raise RuntimeError("Voice conversion failed: " + stderr.decode()[:300])
                temporary.replace(target)
                entry = {**line, "voice": voice, "rate": rate, "pitch": pitch, "file": "res://" + str(target.relative_to(ROOT)), **timing(target), "bytes": target.stat().st_size, "sha256": hashlib.sha256(target.read_bytes()).hexdigest()}
                manifest["clips"][key] = entry
                job["status"] = "complete"; job["audioSha256"] = entry["sha256"]; record()
                print("VOICE", len(manifest["clips"]), "/", len(lines), line["speaker"], key, flush=True)
            except Exception as error:
                job["status"] = "failed"; job["error"] = str(error)[:400]; record()
                print("FAILED VOICE", key, str(error)[:180], flush=True)

    await asyncio.gather(*(render(line) for line in lines))
    manifest["generatedAt"] = datetime.now(timezone.utc).isoformat()
    manifest["plannedClips"] = len(lines)
    manifest["missingClips"] = [key for key, job in ledger["jobs"].items() if job["status"] != "complete"]
    atomic_json(output / "manifest.json", manifest)
    record()
    if manifest["missingClips"]:
        raise SystemExit("Voice batch incomplete; preserve the ledger and failed raw files before retrying.")
    print("Prepared offline voice clips:", len(manifest["clips"]), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "assets/audio/voices")
    parser.add_argument("--cache", type=Path, default=ROOT / ".voice-cache")
    parser.add_argument("--ledger", type=Path)
    parser.add_argument("--speakers", default="")
    parser.add_argument("--concurrency", type=int, default=2)
    parser.add_argument("--refresh-timing", action="store_true", help="Refresh existing container metadata without any synthesis request")
    arguments = parser.parse_args()
    if not 1 <= arguments.concurrency <= 4:
        parser.error("concurrency must be 1..4")
    if arguments.refresh_timing:
        refresh_timing(arguments.output)
    else:
        asyncio.run(main(arguments))
