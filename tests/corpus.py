#!/usr/bin/env python3
"""Independent synthesized regression corpus contributed by Muse, verified by RayGuo."""
import json, pathlib, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
bin_path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / '_build/native/debug/build/cmd/main/main.exe'
# Expected severity/code pairs from the independent corpus, translated to our public diagnostic contract.
# A source locale can be explicitly chosen in a future richer API; missing any translation
# and placeholder mismatch are warnings by default, not silently accepted as valid data.
expected = {
    'invalid_bad_locale': (1, 'GODOT_LOCALE_HEADER', 'error'),
    'invalid_bom': (1, 'CSV_BOM', 'error'),
    'invalid_context_duplicate': (1, 'GODOT_DUPLICATE_KEY', 'error'),
    'invalid_duplicate_key': (1, 'GODOT_DUPLICATE_KEY', 'error'),
    'invalid_duplicate_locale': (1, 'GODOT_DUPLICATE_HEADER', 'error'),
    'invalid_empty_key': (1, 'GODOT_ORPHAN_CONTINUATION', 'error'),
    'invalid_empty_source': (0, 'GODOT_MISSING_TRANSLATION', 'warning'),
    'invalid_not_utf8': (1, 'CSV_UTF8', 'error'),
    'invalid_placeholder_mismatch': (0, 'GODOT_PLACEHOLDER_MISMATCH', 'warning'),
    'invalid_plural_orphan': (1, 'GODOT_ORPHAN_CONTINUATION', 'error'),
    'invalid_pluralrule': (1, 'GODOT_PLURAL_RULE_STRUCTURE', 'error'),
    'invalid_ragged_row': (1, 'GODOT_ROW_WIDTH', 'error'),
    'invalid_special_first_column': (1, 'GODOT_SPECIAL_FIRST_COLUMN', 'error'),
    'invalid_unquoted_comma': (1, 'GODOT_ROW_WIDTH', 'error'),
    'valid_basic': (0, 'GODOT_MISSING_TRANSLATION', 'warning'),
    'valid_context': (0, None, None),
    'valid_plural': (0, None, None),
}
files = sorted((root / 'fixtures' / 'independent').glob('*.csv'))
assert {p.stem for p in files} == set(expected), 'corpus file set mismatch'
for p in files:
    rc, code, severity = expected[p.stem]
    r = subprocess.run([str(bin_path), '--json', str(p)], capture_output=True, text=True, timeout=30)
    assert r.returncode == rc, (p.name, r.returncode, r.stderr, r.stdout)
    diag = json.loads(r.stdout)
    if code is None:
        assert not diag, (p.name, diag)
    else:
        assert any(d['code'] == code and d['severity'] == severity for d in diag), (p.name, diag)
    if rc == 0:
        assert all(d['severity'] != 'error' for d in diag), (p.name, diag)
    print('PASS', p.name, 'exit', rc, 'diagnostics', len(diag))
print(f'{len(files)} independent corpus cases passed')
