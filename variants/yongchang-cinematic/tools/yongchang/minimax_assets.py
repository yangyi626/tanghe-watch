#!/usr/bin/env python3
"""Offline asset production. No credentials are embedded in the shipped game.

Run with --worker in a private terminal. Enter a key once, then provide JSON lines:
{"manifest":"data/yongchang/production/courtyard.json"}
{"resume":".local/ai-jobs/minimax/act01-opening.json"}
No automatic POST retries. An uncertain request must be reconciled manually.
"""
import argparse
import base64
import datetime as dt
import fcntl
import getpass
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[2]
JOBS = ROOT / '.local/ai-jobs/minimax'
API = 'https://api.minimax.cn'
MEMORY_CLI = Path('/root/.codex/skills/project-memory/scripts/memory_ctl.py')


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile('w', dir=path.parent, delete=False) as out:
        json.dump(value, out, ensure_ascii=False, indent=2)
        out.flush()
        os.fsync(out.fileno())
    os.replace(out.name, path)


def ledger(job, status):
    if not MEMORY_CLI.exists():
        return
    result = subprocess.run([
        sys.executable, str(MEMORY_CLI), '--workspace-root', '/root', 'append-job', 'qin-exe',
        # Keep one identity from pre-submit checkpoint through terminal status.
        # Switching to the provider ID left the pre-submit entry pending forever.
        '--job-id', job['reference'], '--platform', 'minimax',
        '--purpose', job['purpose'], '--cost-risk', job['cost_risk'], '--status', status,
        '--status-query', 'Read ' + str(JOBS / (job['name'] + '.json')) +
        ('; GET /v2/query/video_generation/' + job['task_id'] if job.get('task_id') else '; never repeat POST')
    ], capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError('Asset was checkpointed locally, but ledger append failed; reconcile before continuing.')


def request(key, method, route, payload=None):
    with tempfile.TemporaryDirectory(prefix='yc-minimax-') as directory:
        body = Path(directory) / 'body.json'
        response = Path(directory) / 'response.json'
        args = ['curl', '--silent', '--show-error', '--max-time', '600',
                '--request', method, '--header', '@-', '--output', str(response),
                '--write-out', '%{http_code}', API + route]
        if payload is not None:
            write_json(body, payload)
            args += ['--data-binary', '@' + str(body)]
        result = subprocess.run(args, input='Authorization: Bearer ' + key +
                                '\nContent-Type: application/json\n', text=True, capture_output=True)
        if result.returncode:
            raise RuntimeError('Transport failed. Submission may have succeeded; automatic retry is disabled.')
        try:
            data = json.loads(response.read_text())
        except (ValueError, OSError):
            raise RuntimeError('Non-JSON response, HTTP ' + result.stdout[-3:]) from None
        if result.stdout[-3:] not in ('200', '201', '202'):
            # Error messages can echo user inputs. Only expose bounded status codes.
            code = data.get('base_resp', {}).get('status_code', data.get('error', {}).get('code', 'unknown'))
            raise RuntimeError(f'Provider rejected request: HTTP {result.stdout[-3:]}, code {code}.')
        if data.get('base_resp', {}).get('status_code', 0) != 0 or data.get('error'):
            raise RuntimeError('Provider returned an error: ' + str(data.get('base_resp', {}).get('status_code', 'unknown')))
        return data


def download(url, destination):
    if not url.startswith('https://') or any(c in url for c in '\r\n'):
        raise ValueError('Expected HTTPS media URL.')
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(destination.suffix + '.part')
    # URL uses stdin config; no credential or expiring URL appears in process argv.
    config = 'url = "' + url.replace('\\', '\\\\').replace('"', '\\"') + '"\n'
    result = subprocess.run(['curl', '--silent', '--show-error', '--fail', '--location',
                             '--max-time', '600', '--config', '-', '--output', str(temporary)],
                            input=config, capture_output=True, text=True)
    if result.returncode or not temporary.exists() or temporary.stat().st_size < 128:
        raise RuntimeError('Media download failed. Resume the existing job; do not resubmit.')
    os.replace(temporary, destination)


def reserve_video(job, payload):
    baseline = json.loads((ROOT / 'data/yongchang/video_budget.json').read_text())
    approval = baseline['rounds'][job.get('approval_round', '')]
    shot = approval['shots'][job.get('shot', '')]
    if (payload.get('duration') != shot['duration_seconds'] or
            payload.get('resolution') != '768P' or payload.get('model') != 'MiniMax-H3' or
            payload.get('aspect_ratio') != '16:9' or payload.get('generate_audio') is not False):
        raise ValueError('Video payload differs from the approved shot specifications.')
    JOBS.mkdir(parents=True, exist_ok=True)
    with (JOBS / 'video-budget.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        budget_path = JOBS / 'video-budget.json'
        budget = json.loads(budget_path.read_text()) if budget_path.exists() else {'reservations': []}
        def exposure(reservation):
            # Keep rejected attempts in history. Only a reconciled input rejection
            # with explicitly empty provider usage releases its billing reserve.
            path = JOBS / (reservation['name'] + '.json')
            previous = json.loads(path.read_text()) if path.exists() else {}
            rejected = (previous.get('status') == 'failed' and
                        str(previous.get('provider_error', {}).get('code')) == '1026' and
                        'usage' in previous and previous['usage'] == {})
            return 0 if rejected else 1
        if sum(exposure(r) for r in budget['reservations']) >= baseline['maximum_billable_videos']:
            raise ValueError('All 8 video billing reserves are used; reconcile pending charges first.')
        used = [r for r in budget['reservations'] if r.get('approval_round') == job['approval_round']]
        if sum(exposure(r) for r in used) >= approval['maximum_billable_videos']:
            raise ValueError('This approval round has reached its video billing limit.')
        budget['reservations'].append({'reference': job['reference'], 'name': job['name'],
                                       'approval_round': job['approval_round'], 'shot': job['shot'],
                                       'duration': payload['duration'], 'resolution': '768P', 'status': 'reserved',
                                       'reserved_at': job['created_at']})
        write_json(budget_path, budget)
        return len(budget['reservations'])


def publish(job):
    destination = ROOT / job['output']
    # The provider can return JPEG bytes even when the requested output is PNG.
    # Keep the committed file's encoding consistent with its extension.
    if job['kind'] == 'image' and destination.suffix.lower() == '.png' and not destination.read_bytes().startswith(b'\x89PNG\r\n\x1a\n'):
        from PIL import Image
        job['source_sha256'] = hashlib.sha256(destination.read_bytes()).hexdigest()
        with Image.open(destination) as source:
            source.load()
            source.save(destination, format='PNG')
        job['normalization'] = 'Decoded provider image and encoded losslessly as PNG; no new generation.'
    job['sha256'] = hashlib.sha256(destination.read_bytes()).hexdigest()
    job['bytes'] = destination.stat().st_size
    job['status'] = 'succeeded'
    write_json(JOBS / (job['name'] + '.json'), job)
    public = {k: v for k, v in job.items() if k not in ('response', 'media_url')}
    write_json(destination.with_suffix(destination.suffix + '.provenance.json'), public)
    ledger(job, 'succeeded')
    print(json.dumps({'name': job['name'], 'status': 'succeeded', 'output': job['output'],
                      'bytes': job['bytes']}, ensure_ascii=False), flush=True)


def resume(key, job):
    if job['status'] in ('succeeded', 'failed', 'cancelled'):
        print('Already terminal (' + job['status'] + '): ' + job['name'], flush=True)
        return
    if job['kind'] == 'video':
        if not job.get('task_id'):
            raise RuntimeError('Unknown submission outcome. Reconcile in provider console; no new POST allowed.')
        while True:
            response = request(key, 'GET', '/v2/query/video_generation/' + job['task_id'])
            task = response.get('task', response)
            status = task.get('status', 'unknown').lower()
            if 'usage' in task:
                job['usage'] = task['usage']
            if task.get('error'):
                job['provider_error'] = task['error']
            if job['status'] != status:
                job['status'] = status
                write_json(JOBS / (job['name'] + '.json'), job)
                ledger(job, status if status in ('queued', 'running', 'failed', 'cancelled') else 'unknown')
                print(json.dumps({'name': job['name'], 'status': status}), flush=True)
            if status == 'succeeded':
                job['media_url'] = task['content']['url']
                break
            if status in ('failed', 'cancelled'):
                write_json(JOBS / (job['name'] + '.json'), job)
                error = task.get('error', {})
                print(json.dumps({'name': job['name'], 'provider_error_code': error.get('code'),
                                  'provider_error': str(error.get('message', ''))[:300]}), flush=True)
                raise RuntimeError('Video ended with status ' + status + '. Slot remains consumed.')
            time.sleep(10)
    if job.get('media_url'):
        download(job['media_url'], ROOT / job['output'])
    elif job.get('response'):
        response = job['response']
        if job['kind'] in ('image', 'image_edit'):
            item = response['data'][0]
            if item.get('b64_json'):
                (ROOT / job['output']).write_bytes(base64.b64decode(item['b64_json']))
            else:
                download(item['url'], ROOT / job['output'])
        else:
            audio = response['data']['audio']
            if audio.startswith('https://'):
                download(audio, ROOT / job['output'])
            else:
                (ROOT / job['output']).write_bytes(bytes.fromhex(audio))
    else:
        raise RuntimeError('No response recorded. Reconcile before submitting again.')
    publish(job)


def generate(key, manifest_path):
    manifest = json.loads((ROOT / manifest_path).read_text())
    name = manifest['name']
    if not name.replace('-', '').replace('_', '').isalnum():
        raise ValueError('Invalid job name.')
    job_path = JOBS / (name + '.json')
    if job_path.exists():
        return resume(key, json.loads(job_path.read_text()))
    payload = dict(manifest['payload'])
    def local_image(reference):
        source = (ROOT / reference).resolve()
        if ROOT / 'assets/yongchang' not in source.parents:
            raise ValueError('Image references must be under assets/yongchang.')
        mime = 'image/png' if source.suffix == '.png' else 'image/jpeg'
        return 'data:' + mime + ';base64,' + base64.b64encode(source.read_bytes()).decode('ascii')
    if manifest['kind'] == 'image_edit':
        # Keep local references reproducible without persisting large data URIs.
        payload['images'] = []
        for reference in manifest['references']:
            payload['images'].append({'image_url': local_image(reference)})
    if manifest['kind'] == 'video':
        for item in payload.get('content', []):
            if item.get('type') == 'image_url' and 'local_path' in item['image_url']:
                item['image_url'] = {'url': local_image(item['image_url']['local_path'])}
    output = (ROOT / manifest['output']).resolve()
    if ROOT / 'assets/yongchang' not in output.parents:
        raise ValueError('Output must be under assets/yongchang.')
    output.parent.mkdir(parents=True, exist_ok=True)
    job = {k: manifest[k] for k in ['name', 'kind', 'purpose', 'output']}
    job.update(reference='mm-' + uuid.uuid4().hex, created_at=dt.datetime.now(dt.timezone.utc).isoformat(),
               status='unknown', model=manifest['payload']['model'],
               cost_risk='Reserves one of at most 8 billable videos globally, 768P, <=15s; uncertain charges stay reserved' if job['kind'] == 'video' else 'Authorized image/voice generation')
    if job['kind'] == 'video':
        job.update(approval_round=manifest['approval_round'], shot=manifest['shot'])
        job['video_slot'] = reserve_video(job, manifest['payload'])
    write_json(job_path, job)  # Before network I/O, so uncertainty cannot trigger another POST.
    ledger(job, 'unknown')
    route = {'image': '/v1/images/generations', 'image_edit': '/v1/images/edits',
             'voice': '/v1/t2a_v2', 'video': '/v2/video_generation'}[job['kind']]
    response = request(key, 'POST', route, payload)
    if job['kind'] == 'video':
        task = response.get('task', {})
        job['task_id'] = response.get('task_id') or task.get('task_id') or task.get('id') or response.get('id')
        if not job['task_id']:
            write_json(job_path, job)
            raise RuntimeError('Video submitted but task ID missing. Reconcile before continuing.')
        job['status'] = 'submitted'
    else:
        job['response'] = response
    write_json(job_path, job)
    ledger(job, 'submitted')
    resume(key, job)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--worker', action='store_true')
    args = parser.parse_args()
    if not args.worker:
        parser.error('Use --worker; key is entered through a hidden terminal prompt.')
    key = os.environ.get('MINIMAX_API_KEY') or getpass.getpass('MiniMax key (hidden): ')
    if not key.strip() or any(c in key for c in '\r\n'):
        raise SystemExit('Invalid key.')
    print('Worker ready. Awaiting manifest/resume JSON lines.', flush=True)
    for line in sys.stdin:
        try:
            command = json.loads(line)
            if command.get('quit'):
                break
            if 'manifest' in command:
                generate(key, command['manifest'])
            elif 'resume' in command:
                resume(key, json.loads((ROOT / command['resume']).read_text()))
        except Exception as error:
            print(json.dumps({'status': 'needs_review', 'message': str(error)[:200]}, ensure_ascii=False), flush=True)


if __name__ == '__main__':
    main()
