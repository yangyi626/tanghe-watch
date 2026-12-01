#!/usr/bin/env python3
"""Build the self-contained first-act desktop sample, without publishing it."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]


def digest(path: Path) -> str:
    with path.open('rb') as source:
        return hashlib.file_digest(source, 'sha256').hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(['git', *args], cwd=ROOT, text=True).strip()


def build(args: argparse.Namespace) -> None:
    godot = shutil.which(args.godot)
    if godot is None:
        raise SystemExit('Godot 4.5.1 executable was not found. Use --godot PATH.')
    dirty = bool(git('status', '--porcelain'))
    if dirty and not args.candidate:
        raise SystemExit('Commit the source first, or use --candidate for a local review build.')
    output = args.output.resolve()
    if output.exists():
        raise SystemExit(f'Output already exists; keep it and choose another directory: {output}')
    output.mkdir(parents=True)
    # Avoid importing generated binaries if output lives inside this project.
    (output / '.gdignore').touch()
    head = git('rev-parse', 'HEAD')
    version = subprocess.check_output([godot, '--version'], text=True).strip()
    if not version.startswith('4.5.1.stable.'):
        raise SystemExit('This sample is verified with Godot 4.5.1 stable.')
    platforms = {
        'windows': ('Yongchang Windows', 'ShouwangYongchang.exe'),
        'linux': ('Yongchang Linux', 'ShouwangYongchang.x86_64'),
    }
    with ExitStack() as stack:
        env = os.environ.copy()
        if args.templates:
            # An isolated template search directory avoids hard-coded local paths
            # in the checked-in preset and leaves the user's Godot setup alone.
            template_source = args.templates.resolve()
            for filename in ['linux_release.x86_64', 'windows_release_x86_64.exe']:
                if not (template_source / filename).is_file():
                    raise SystemExit(f'Missing export template: {filename}')
            temporary = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix='yongchang-export-')))
            target = temporary / 'godot/export_templates/4.5.1.stable'
            target.parent.mkdir(parents=True)
            target.symlink_to(template_source, target_is_directory=True)
            env['XDG_DATA_HOME'] = str(temporary)
        for platform in args.platforms:
            preset, binary = platforms[platform]
            directory = output / platform
            directory.mkdir()
            with (output / f'{platform}-export.log').open('w') as log:
                result = subprocess.run(
                    [godot, '--headless', '--path', str(ROOT), '--export-release', preset, str(directory / binary)],
                    cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT,
                )
            if result.returncode or not (directory / binary).is_file():
                raise SystemExit(f'{platform} export failed. See {output / (platform + "-export.log")}')
            if platform == 'linux':
                (directory / binary).chmod(0o755)
            shutil.copy2(ROOT / 'docs/shouwang-yongchang/PLAYTEST.md', directory / '试玩说明.txt')
            shutil.copy2(ROOT / 'docs/shouwang-yongchang/ASSET_CREDITS.md', directory / '素材来源.txt')
            licenses = directory / 'licenses'
            licenses.mkdir()
            shutil.copy2(ROOT / 'LICENSE', licenses / 'SOURCE-MIT.txt')
            shutil.copy2(ROOT / 'assets/fonts/NotoSansCJK-OFL.txt', licenses / 'NotoSansCJK-OFL.txt')
            shutil.copy2(ROOT / 'docs/shouwang-yongchang/GODOT_LICENSE.txt', licenses / 'GODOT_LICENSE.txt')
            shutil.copy2(ROOT / 'docs/shouwang-yongchang/GODOT_THIRDPARTY.txt', licenses / 'GODOT_THIRDPARTY.txt')
    if git('rev-parse', 'HEAD') != head or (not dirty and git('status', '--porcelain')):
        raise SystemExit('Source changed during export; keep these candidates and rebuild.')
    manifest = {
        'product': '守望·永昌', 'scope': '第一幕体验样章', 'version': '0.1.1',
        'source_commit': head, 'uncommitted_candidate': dirty, 'godot': version,
        'files': [],
    }
    for platform in args.platforms:
        directory = output / platform
        for path in sorted(directory.rglob('*')):
            if path.is_file():
                manifest['files'].append({'path': str(path.relative_to(output)), 'bytes': path.stat().st_size, 'sha256': digest(path)})
        archive = output / f'ShouwangYongchang-Act01-0.1.1-{platform}-x86_64.zip'
        with zipfile.ZipFile(archive, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as package:
            for path in sorted(directory.rglob('*')):
                if path.is_file():
                    package.write(path, Path('ShouwangYongchang') / path.relative_to(directory))
        manifest['files'].append({'path': archive.name, 'bytes': archive.stat().st_size, 'sha256': digest(archive)})
    (output / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'output': str(output), 'candidate': dirty, 'platforms': args.platforms}, ensure_ascii=False))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--templates', type=Path, help='Directory containing the official 4.5.1 export templates (optional if installed).')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--platforms', nargs='+', choices=['windows', 'linux'], default=['windows', 'linux'])
    parser.add_argument('--candidate', action='store_true', help='Allow an explicitly marked uncommitted local review build.')
    build(parser.parse_args())


if __name__ == '__main__':
    main()
