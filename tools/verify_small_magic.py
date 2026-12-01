#!/usr/bin/env python3
"""Check the vendored tag against its per-file content manifest, without network access."""
from pathlib import Path
import hashlib
import json

root = Path(__file__).resolve().parents[1]
manifest = json.loads((root / 'third_party/small-magic.SOURCE.json').read_text())
snapshot = root / 'third_party/small-magic'
for name, entry in manifest['files'].items():
    path = snapshot / name
    assert path.is_file(), f'Missing upstream file: {name}'
    assert path.stat().st_size == entry['bytes'], f'Changed upstream size: {name}'
    assert hashlib.sha256(path.read_bytes()).hexdigest() == entry['sha256'], f'Changed upstream bytes: {name}'
for required in ['LICENSE', 'LICENCE-NOTES.md', 'MISSING_ASSETS.md', 'public/CREDITS.md',
                 'public/LICENSES/CC-BY-4.0.txt', 'public/LICENSES/CC0-1.0.txt',
                 'vendor/three-avbd/LICENSE', 'vendor/three-avbd/THIRD_PARTY_NOTICES.md']:
    assert required in manifest['files'], f'Missing license/asset boundary: {required}'
assert not any(name.startswith(('public/people/', 'public/audio/', 'mixamo/', 'sonniss/'))
               and name.endswith(('.ogg', '.glb', '.fbx', '.wav')) for name in manifest['files'])
print(f"Small Magic {manifest['tag']}: {len(manifest['files'])} original files and license notices match {manifest['commit']}.")
