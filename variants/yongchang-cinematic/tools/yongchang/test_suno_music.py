"""Offline coverage for paid submission safety and resumable media retrieval."""
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from subprocess import CompletedProcess
from unittest.mock import patch
from urllib.error import URLError

import suno_music as suno


KEY = "test-only-key"


def response(data, mime="application/json"):
    stream = io.BytesIO(data if isinstance(data, bytes) else json.dumps(data).encode())
    stream.headers = {"Content-Type": mime}
    return stream


def success(urls):
    return {"data": {"status": "SUCCESS", "data": {
        "clips": [{"audio_url": url} for url in urls]}}}


class SunoTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.job = self.root / "job.json"
        self.output = self.root / "music"
        self.silence = contextlib.redirect_stdout(io.StringIO())
        self.silence.__enter__()
        self.addCleanup(self.silence.__exit__, None, None, None)
        # Every test starts with external HTTP disabled. Individual tests supply
        # fake HTTP responses at the transport boundary; no paid calls are made.
        self.transport = patch.object(suno, "urlopen", side_effect=AssertionError("Unexpected network"))
        self.network = self.transport.start()
        self.addCleanup(self.transport.stop)

    def saved_job(self):
        suno.write_json(self.job, {"task_id": "task-123", "status": "submitted",
                                   "request": suno.music_request("归乡，古琴纯器乐")})

    def test_submit_exact_wire_contract_and_persist_id(self):
        self.network.side_effect = None
        self.network.return_value = response({"data": "task-123"})
        result = suno.submit("  守望  ", self.job, KEY)
        request = self.network.call_args.args[0]
        self.assertEqual(request.full_url, suno.BASE_URL + "/submit/music")
        self.assertEqual(request.method, "POST")
        self.assertEqual(request.get_header("Authorization"), "Bearer " + KEY)
        self.assertEqual(json.loads(request.data), {
            "model": "suno-v6", "input_type": "10",
            "gpt_description_prompt": "守望", "mv": "chirp-v6"})
        self.assertEqual(result["task_id"], "task-123")
        self.assertEqual(json.loads(self.job.read_text())["task_id"], "task-123")
        self.assertNotIn(KEY, self.job.read_text())

    def test_existing_job_never_posts(self):
        self.saved_job()
        with self.assertRaises(suno.MusicError):
            suno.submit("music", self.job, KEY)
        self.network.assert_not_called()

    def test_ambiguous_submission_is_recorded_and_cannot_repeat(self):
        self.network.side_effect = URLError("request timed out")
        with self.assertRaises(suno.MusicError):
            suno.submit("music", self.job, KEY)
        self.assertEqual(json.loads(self.job.read_text())["status"], "submission_unknown")
        with self.assertRaises(suno.MusicError):
            suno.submit("music", self.job, KEY)
        self.assertEqual(self.network.call_count, 1)

    def test_missing_task_id_does_not_trigger_retry(self):
        self.network.side_effect = None
        self.network.return_value = response({"data": {"error": "unavailable"}})
        with self.assertRaises(suno.MusicError):
            suno.submit("music", self.job, KEY)
        self.assertEqual(json.loads(self.job.read_text())["status"], "submission_unknown")
        self.assertEqual(self.network.call_count, 1)

    def test_missing_key_does_not_create_job_or_call_service(self):
        with self.assertRaises(suno.MusicError):
            suno.submit("music", self.job, "")
        with self.assertRaises(suno.MusicError):
            suno.fetch(self.job, "", self.output)
        self.assertFalse(self.job.exists())
        self.network.assert_not_called()

    def test_download_all_clips_without_forwarding_key_to_cdn(self):
        self.saved_job()
        urls = ["https://cdn.example/one.m4a?signature=private-one",
                "https://cdn.example/two.mp3?signature=private-two"]
        self.network.side_effect = [response(success(urls)), response(b"audio-one", "audio/mp4"),
                                    response(b"audio-two", "audio/mpeg")]
        result = suno.fetch(self.job, KEY, self.output)
        self.assertEqual([Path(f["path"]).read_bytes() for f in result["files"]],
                         [b"audio-one", b"audio-two"])
        requests = [call.args[0] for call in self.network.call_args_list]
        self.assertEqual(requests[0].method, "GET")
        self.assertEqual(requests[0].full_url, suno.BASE_URL + "/fetch/task-123")
        self.assertEqual(requests[0].get_header("Authorization"), "Bearer " + KEY)
        for request in requests[1:]:
            self.assertIsNone(request.get_header("Authorization"))
        manifest = next(self.output.rglob("provenance.json")).read_text()
        for private_text in [KEY, "signature=", "https://cdn.example"]:
            self.assertNotIn(private_text, manifest + self.job.read_text())
        self.network.reset_mock()
        self.assertEqual(suno.fetch(self.job, KEY, self.output), result)
        self.network.assert_not_called()

    def test_pending_tasks_are_polled_every_ten_seconds(self):
        self.saved_job()
        self.network.side_effect = [response({"data": {"status": "PENDING"}}),
                                    response(success(["https://cdn.example/music.m4a"])),
                                    response(b"audio", "audio/mp4")]
        with patch.object(suno.time, "sleep") as sleep:
            result = suno.fetch(self.job, KEY, self.output, wait=True)
        sleep.assert_called_once_with(10)
        self.assertEqual(result["status"], "downloaded")

    def test_timeout_then_resume_uses_original_task(self):
        self.saved_job()
        self.network.side_effect = [response({"data": {"status": "PENDING"}})]
        with patch.object(suno.time, "monotonic", side_effect=[0, 11]):
            with self.assertRaisesRegex(suno.MusicError, "timed out"):
                suno.fetch(self.job, KEY, self.output, wait=True, timeout=10)
        self.network.side_effect = [response(success(["https://cdn.example/music.m4a"])),
                                    response(b"audio", "audio/mp4")]
        self.assertEqual(suno.fetch(self.job, KEY, self.output)["status"], "downloaded")
        self.assertEqual(json.loads(self.job.read_text())["task_id"], "task-123")
        self.assertTrue(all(call.args[0].get_method() == "GET" for call in self.network.call_args_list))

    def test_failed_job_is_saved_without_resubmission(self):
        self.saved_job()
        self.network.side_effect = None
        self.network.return_value = response({"data": {"status": "FAILED"}})
        with self.assertRaisesRegex(suno.MusicError, "FAILED"):
            suno.fetch(self.job, KEY, self.output, wait=True)
        self.assertEqual(json.loads(self.job.read_text())["status"], "FAILED")
        self.assertEqual(self.network.call_count, 1)

    def test_failed_download_can_resume_without_another_post(self):
        self.saved_job()
        done = success(["https://cdn.example/music.m4a"])
        self.network.side_effect = [response(done), URLError("CDN offline")]
        with self.assertRaises(suno.MusicError):
            suno.fetch(self.job, KEY, self.output)
        self.network.side_effect = [response(done), response(b"audio", "audio/mp4")]
        self.assertEqual(suno.fetch(self.job, KEY, self.output)["status"], "downloaded")
        self.assertFalse(list(self.output.rglob("*.part")))
        self.assertTrue(all(call.args[0].get_method() == "GET" for call in self.network.call_args_list))

    def test_non_audio_downloads_do_not_leave_output(self):
        for data, mime in [(b"<html>Error</html>", "text/html"), (b"", "audio/mp4")]:
            with self.subTest(mime=mime):
                self.network.side_effect = None
                self.network.return_value = response(data, mime)
                with self.assertRaises(suno.MusicError):
                    suno.download_audio("https://cdn.example/music.m4a", self.output / "clip")
                self.assertFalse(list(self.output.glob("*")))

    def test_curl_sends_credentials_only_via_stdin(self):
        with patch.object(suno.subprocess, "run", return_value=CompletedProcess([], 0, '{"data":"task-456"}\n200', '')) as run:
            result = suno.request_json_curl("POST", "/submit/music", KEY, suno.music_request("守望"))
        self.assertEqual(result, {"data": "task-456"})
        args = run.call_args.args[0]
        self.assertNotIn(KEY, " ".join(args))
        self.assertEqual(args[args.index("--header") + 1], "@-")
        self.assertIn("Authorization: Bearer " + KEY, run.call_args.kwargs["input"])
        self.assertEqual(json.loads(args[args.index("--data-binary") + 1])["model"], "suno-v6")
        self.assertNotIn("--retry", args)

    def test_curl_errors_are_sanitized_and_never_retried(self):
        for code, stdout, stderr in [(0, 'private response\n403', ''),
                                      (28, '', 'timeout with private data'),
                                      (0, 'private invalid JSON\n200', '')]:
            with self.subTest(code=code, stdout=stdout):
                with patch.object(suno.subprocess, "run", return_value=CompletedProcess([], code, stdout, stderr)) as run:
                    with self.assertRaises(suno.MusicError) as raised:
                        suno.request_json_curl("GET", "/fetch/task-123", KEY)
                run.assert_called_once()
                self.assertNotIn("private", str(raised.exception))
                self.assertNotIn(KEY, str(raised.exception))

    def test_curl_media_download_keeps_signed_url_and_key_out_of_arguments(self):
        url = 'https://cdn.example/clip?signature=private&quote="x"'

        def download(args, **kwargs):
            Path(args[args.index("--output") + 1]).write_bytes(b"audio-content")
            self.assertNotIn(url, " ".join(args))
            self.assertNotIn(KEY, " ".join(args) + kwargs["input"])
            self.assertNotIn("Authorization", kwargs["input"])
            self.assertIn('quote=\\"x\\"', kwargs["input"])
            self.assertEqual(args[args.index("--proto-redir") + 1], "=https")
            return CompletedProcess([], 0, "200\naudio/mpeg", "")

        with patch.object(suno.subprocess, "run", side_effect=download):
            item = suno.download_audio_curl(url, self.output / "clip")
        self.assertEqual(Path(item["path"]).suffix, ".mp3")
        self.assertEqual(Path(item["path"]).read_bytes(), b"audio-content")
        self.assertEqual(item["bytes"], 13)

    def test_curl_media_failures_remove_partial_files(self):
        for code, metadata, body in [(22, "403\ntext/html", b"denied"),
                                      (0, "200\ntext/html", b"document"),
                                      (0, "200\naudio/mp4", b"")]:
            with self.subTest(code=code, metadata=metadata):
                def download(args, **kwargs):
                    Path(args[args.index("--output") + 1]).write_bytes(body)
                    return CompletedProcess([], code, metadata, "private CDN failure")
                with patch.object(suno.subprocess, "run", side_effect=download):
                    with self.assertRaises(suno.MusicError) as raised:
                        suno.download_audio_curl("https://cdn.example/clip.m4a", self.output / "clip")
                self.assertNotIn("private", str(raised.exception))
                self.assertFalse(list(self.output.glob("*")))

    def test_curl_media_rejects_invalid_urls_before_network(self):
        with patch.object(suno.subprocess, "run") as run:
            for url in ["http://cdn.example/clip", "https://cdn.example/clip\nurl=other", None]:
                with self.assertRaises(suno.MusicError):
                    suno.download_audio_curl(url, self.output / "clip")
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
