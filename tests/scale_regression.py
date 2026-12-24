#!/usr/bin/env python3
"""Deterministic 10k/50k CSV regression with timed observations, not speed gates."""
import csv
import json
import pathlib
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
BINARY = pathlib.Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / '_build/native/debug/build/cmd/main/main.exe'


def fixture(path, count, inject=False):
    with path.open('w', encoding='utf-8', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['keys', 'en', 'fr', 'zh_CN'])
        for i in range(count):
            # An embedded newline in each translation shifts later physical lines by 3.
            if inject and i == 10:
                writer.writerow([f'ITEM_{i}', 'First\nSecond', 'Premier\nDeuxième', '第一行\n第二行'])
            elif inject and i == 199:
                writer.writerow([f'ITEM_{i}', 'Text {count}', '', '翻译 {count}'])
            elif inject and i == 999:
                writer.writerow([f'ITEM_{i}', 'Text {count}', 'Texte', '翻译 {count}'])
            else:
                key = 0 if inject and i == count - 1 else i
                writer.writerow([f'ITEM_{key}', f'Text {i} {{count}}', f'Texte {i} {{count}}', f'翻译 {i} {{count}}'])


def run(path):
    start = time.monotonic()
    result = subprocess.run([str(BINARY), '--json', '--strict', '--source-locale', 'en', str(path)], capture_output=True, text=True, encoding='utf-8', timeout=60)
    seconds = time.monotonic() - start
    return result.returncode, json.loads(result.stdout), seconds


def main():
    with tempfile.TemporaryDirectory(prefix='moonloccheck-scale-') as scratch:
        tmp = pathlib.Path(scratch)
        for size in (10_000, 50_000):
            path = tmp / f'clean-{size}.csv'
            fixture(path, size)
            times = []
            for _ in range(3):
                rc, diagnostics, seconds = run(path)
                assert rc == 0 and diagnostics == [], (size, rc, diagnostics)
                times.append(seconds)
            print(f'PASS {size} rows, {path.stat().st_size} bytes, median {statistics.median(times):.3f}s (3 runs)')
        path = tmp / 'injected.csv'
        fixture(path, 50_000, inject=True)
        rc, diagnostics, seconds = run(path)
        observed = [(x['code'], x['line'], x['column'], x['severity']) for x in diagnostics]
        expected = [
            ('GODOT_MISSING_TRANSLATION', 204, 3, 'error'),
            ('GODOT_PLACEHOLDER_MISMATCH', 1004, 3, 'error'),
            ('GODOT_DUPLICATE_KEY', 50004, 1, 'error'),
        ]
        assert rc == 1 and observed == expected, (rc, diagnostics)
        print(f'PASS 50,000 injected rows: all 3 exact physical diagnostics ({seconds:.3f}s)')


if __name__ == '__main__':
    main()
