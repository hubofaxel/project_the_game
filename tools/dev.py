#!/usr/bin/env python3
"""Small, dependency-free Godot development entry point (Python 3.9+)."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = (ROOT / '.godot-version').read_text().strip()


def engine():
    candidate = os.environ.get('GODOT') or shutil.which('godot') or shutil.which('godot4')
    if not candidate and sys.platform == 'darwin':
        candidate = '/Applications/Godot.app/Contents/MacOS/Godot'
    if not candidate or not Path(candidate).is_file():
        raise RuntimeError('Install Godot ' + EXPECTED + ' or set GODOT to its executable path.')
    version = subprocess.check_output([candidate, '--version'], text=True).strip()
    if not version.startswith(EXPECTED + '.stable'):
        raise RuntimeError(f'Expected Godot {EXPECTED} stable; found {version}. See .godot-version.')
    print('Godot ' + version, flush=True)
    return candidate


def checked(binary, args, timeout=120, completion=None):
    try:
        result = subprocess.run([binary, '--headless', '--path', str(ROOT), *args],
                                cwd=ROOT, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        if exc.stdout:
            print(exc.stdout.decode(errors='replace'), end='', flush=True)
        raise RuntimeError(f'Godot timed out after {timeout}s: ' + ' '.join(args)) from exc
    print(result.stdout, end='', flush=True)
    # Godot can report script/resource errors while returning exit code zero.
    if result.returncode or re.search(r'(?:SCRIPT ERROR|ERROR):', result.stdout):
        raise RuntimeError('Godot validation failed: ' + ' '.join(args))
    if completion and not any(re.fullmatch(completion, line) for line in result.stdout.splitlines()):
        raise RuntimeError('Godot exited without confirming test completion: ' + ' '.join(args))
    return result.stdout


def check_imports():
    # Godot can silently reuse a failed .import sidecar even on a clean checkout.
    for sidecar in sorted((ROOT / 'assets').rglob('*.import')):
        if 'valid=false' in sidecar.read_text(encoding='utf-8').splitlines():
            raise RuntimeError(f'Invalid asset import: {sidecar.relative_to(ROOT)}')


def isolated_script(script, *args):
    return ['--script', f'res://{script}.gd', '--', '--no-settings', *args]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['check', 'check-levels', 'editor', 'run', 'playtest'])
    parser.add_argument('level', nargs='?', type=int, help='playtest only: starting level (default 1)')
    args = parser.parse_args()
    if args.level is not None and args.action != 'playtest':
        parser.error('Only playtest accepts a starting level.')
    binary = engine()
    if args.action in ('editor', 'run'):
        command = [binary, '--path', str(ROOT)]
        if args.action == 'editor':
            command.append('--editor')
        return subprocess.call(command, cwd=ROOT)

    checked(binary, ['--editor', '--import'])
    check_imports()
    if args.action == 'playtest':
        level = args.level if args.level is not None else 1
        return subprocess.call([binary, '--path', str(ROOT), *isolated_script('tools/playtest', str(level))],
                               cwd=ROOT)

    if args.action == 'check':
        for script in sorted(ROOT.rglob('*.gd')):
            if '.godot' not in script.parts:
                checked(binary, ['--no-header', '--check-only', '--script', str(script)])
        checked(binary, ['--quit-after', '3', *isolated_script('tools/playtest', '1')],
                completion=r'Playtest: res://scenes/levels/level_1\.tscn with temporary progress')
    # Iterate without waiting for wall time. Keep the full CI run in real time.
    timing = ['--fixed-fps', '60'] if args.action == 'check-levels' else []
    checked(binary, [*timing, *isolated_script('tests/level_authoring')],
            completion=r'PASS: configured level authoring')
    checked(binary, [*timing, *isolated_script('tests/palette')],
            completion=r'PASS: palette colors in \d+ tagged nodes')
    load_log = checked(binary, [*timing, *isolated_script('tests/level_load')], timeout=30,
                       completion=r'PASS: level load rejection and recovery')
    rejection = 'WARNING: Main.load_level rejected a missing level scene. Assign Main.initial_level for startup.'
    if load_log.splitlines().count(rejection) != 2:
        raise RuntimeError('Expected one missing-level warning for cold startup and one for the live request.')
    checked(binary, [*timing, *isolated_script('tests/progression')],
            completion=r'PASS: ordinary coin gate progression')
    checked(binary, [*timing, *isolated_script('tests/smoke')], timeout=300,
            completion=r'Gameplay smoke tests: [1-9]\d* assertions, 0 failures')
    if args.action == 'check':
        print('PASS: imports, all scripts, and gameplay smoke tests.')
    else:
        print('PASS: imports and fixed-step level checks.')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
