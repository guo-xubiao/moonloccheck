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
echo '5 CLI acceptance cases passed'
