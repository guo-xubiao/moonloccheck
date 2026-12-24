#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ $# != 1 ]]; then echo 'Usage: bash tests/engine.sh <godot binary>' >&2; exit 2; fi
engine=$(realpath "$1")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/project" "$tmp/home" "$tmp/cache" "$tmp/config" "$tmp/data"
cp "$root/fixtures/godot/"{project.godot,messages.csv,verify.gd} "$tmp/project/"
export HOME="$tmp/home" XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
"$engine" --headless --path "$tmp/project" --editor --import > "$tmp/import.log" 2>&1 || { cat "$tmp/import.log"; exit 2; }
if grep -Eq '(^ERROR:|SCRIPT ERROR:)' "$tmp/import.log"; then cat "$tmp/import.log"; exit 2; fi
"$engine" --headless --path "$tmp/project" --script verify.gd
