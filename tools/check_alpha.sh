#!/usr/bin/env bash
# Keeps engine caches and test progress out of the player's normal profile.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:=godot}"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" build/windows
run() {
  local name="$1" ; shift
  echo ">>> $name"
  local result=0
  timeout --kill-after=20s 900s "$GODOT" --headless --path . "$@" 2>&1 | tee "$scratch/$name.log" || result=$?
  if grep -E 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|^ERROR:' "$scratch/$name.log" > "$scratch/diagnostics"; then
    head -25 "$scratch/diagnostics" | sed 's/^/::error::/'
    return 1
  fi
  return "$result"
}
run import --import
run media res://tests/media_wiring.tscn
run flow res://tests/flow_runner.tscn
run units res://tests/test_runner.tscn
run playthrough res://tests/playthrough_runner.tscn
run export --export-pack 'Windows Desktop' build/windows/alpha-0.2.pck
python3 tools/check_pck.py build/windows/alpha-0.2.pck
