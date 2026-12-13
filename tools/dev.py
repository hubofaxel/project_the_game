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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['check', 'check-levels', 'editor', 'run'])
    args = parser.parse_args()
    binary = engine()
    if args.action in ('editor', 'run'):
        command = [binary, '--path', str(ROOT)]
        if args.action == 'editor':
            command.append('--editor')
        return subprocess.call(command, cwd=ROOT)

    checked(binary, ['--editor', '--import'])
    if args.action == 'check':
        for script in sorted(ROOT.rglob('*.gd')):
            if '.godot' not in script.parts:
                checked(binary, ['--check-only', '--script', str(script)])
        # The gameplay tests play levels in real time, so they grow with each level.
        checked(binary, ['--script', 'res://tests/smoke.gd'], timeout=300,
                completion=r'Gameplay smoke tests: [1-9]\d* assertions, 0 failures')
    checked(binary, ['--script', 'res://tests/level_authoring.gd'],
            completion=r'PASS: configured level authoring')
    checked(binary, ['--script', 'res://tests/palette.gd'],
            completion=r'PASS: palette colors in \d+ tagged nodes')
    load_log = checked(binary, ['--script', 'res://tests/level_load.gd'], timeout=30,
                       completion=r'PASS: level load rejection and recovery')
    rejection = 'WARNING: Main.load_level rejected a missing level scene. Assign Main.initial_level for startup.'
    if load_log.splitlines().count(rejection) != 2:
        raise RuntimeError('Expected one missing-level warning for cold startup and one for the live request.')
    checked(binary, ['--script', 'res://tests/progression.gd'],
            completion=r'PASS: ordinary coin gate progression')
    if args.action == 'check':
        print('PASS: imports, all scripts, and gameplay smoke tests.')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
