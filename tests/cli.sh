#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
moon build --target native
bin="$root/_build/native/debug/build/cmd/main/main.exe"
if [[ ! -x "$bin" ]]; then echo 'native binary missing:' "$bin"; exit 1; fi
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
printf 'key,en,fr\nGREETING,Hello,Bonjour\n' > "$tmp/ok.csv"
printf 'key,en\nA,Hello\nA,Other\n' > "$tmp/bad.csv"
"$bin" "$tmp/ok.csv" > "$tmp/out"
grep -q '0 error(s)' "$tmp/out"
set +e; "$bin" --json "$tmp/bad.csv" > "$tmp/out"; status=$?; set -e
[[ $status == 1 ]]
python -c 'import json,sys; r=json.load(open(sys.argv[1])); assert r[0]["code"]=="GODOT_DUPLICATE_KEY" and r[0]["line"]==3 and r[0]["column"]==1' "$tmp/out"
printf 'k\ten\nA\tHello\n' | "$bin" --delimiter tab - > "$tmp/out"
grep -q '0 error(s)' "$tmp/out"
set +e; "$bin" "$tmp/missing.csv" > "$tmp/out" 2> "$tmp/err"; status=$?; set -e
[[ $status == 2 ]]; grep -qi 'read' "$tmp/err"
set +e; "$bin" --invalid > "$tmp/out" 2> "$tmp/err"; status=$?; set -e
[[ $status == 2 ]]; grep -qi 'usage' "$tmp/err"
printf 'keys,en,fr\nA,Hello,\n' > "$tmp/warning.csv"
"$bin" --json "$tmp/warning.csv" > "$tmp/out"
python -c 'import json,sys; assert json.load(open(sys.argv[1]))[0]["severity"]=="warning"' "$tmp/out"
set +e; "$bin" --strict --json "$tmp/warning.csv" > "$tmp/out"; status=$?; set -e
[[ $status == 1 ]]
python -c 'import json,sys; d=json.load(open(sys.argv[1]))[0]; assert d["severity"]=="error" and d["code"]=="GODOT_MISSING_TRANSLATION"' "$tmp/out"
printf 'keys,fr,en\nA,Bonjour,\n' > "$tmp/source.csv"
set +e; "$bin" --source-locale en --json "$tmp/source.csv" > "$tmp/out"; status=$?; set -e
[[ $status == 1 ]]
python -c 'import json,sys; assert any(d["code"]=="GODOT_EMPTY_SOURCE" and d["column"]==3 for d in json.load(open(sys.argv[1])))' "$tmp/out"
printf 'keys,tok\nA,toki\n' > "$tmp/version.csv"
"$bin" --godot-version 4.7 "$tmp/version.csv" > "$tmp/out"
set +e; "$bin" --godot-version 4.6 --json "$tmp/version.csv" > "$tmp/out"; status=$?; set -e
[[ $status == 1 ]]
python -c 'import json,sys; assert any(d["code"]=="GODOT_LOCALE_HEADER" for d in json.load(open(sys.argv[1])))' "$tmp/out"
set +e; "$bin" --json "$tmp/ok.csv" "$tmp/bad.csv" > "$tmp/out"; status=$?; set -e
[[ $status == 1 ]]
python -c 'import json,sys; d=json.load(open(sys.argv[1])); assert len(d)==2 and d[0]["path"].endswith("ok.csv") and d[0]["diagnostics"]==[] and d[1]["diagnostics"][0]["code"]=="GODOT_DUPLICATE_KEY" and d[0]["io_error"]==""' "$tmp/out"
set +e; "$bin" --json "$tmp/missing.csv" "$tmp/bad.csv" > "$tmp/out" 2> "$tmp/err"; status=$?; set -e
[[ $status == 2 ]]
python -c 'import json,sys; d=json.load(open(sys.argv[1])); assert len(d)==2 and d[0]["io_error"] and d[1]["diagnostics"][0]["code"]=="GODOT_DUPLICATE_KEY"' "$tmp/out"
set +e; "$bin" --json - "$tmp/ok.csv" > "$tmp/out" 2> "$tmp/err"; status=$?; set -e
[[ $status == 2 ]]
echo '11 CLI acceptance cases passed'    
