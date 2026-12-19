#!/usr/bin/env bash
# Keeps engine caches and test progress out of the player's normal profile.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:=godot}"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
run() {
  local name="$1" ; shift
  echo ">>> $name"
  local result=0 seconds=900
  case "$name" in
    units) seconds=2400 ;;
    playthrough) seconds=3600 ;;
  esac
  timeout --kill-after=20s "$seconds" "$GODOT" --headless --path . "$@" 2>&1 | tee "$scratch/$name.log" || result=$?
  if grep -E 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|^ERROR:|^WARNING: .*(ObjectDB|RID).*leak|resources still in use at exit' "$scratch/$name.log" > "$scratch/diagnostics"; then
    head -25 "$scratch/diagnostics" | sed 's/^/::error::/'
    return 1
  fi
  return "$result"
}
run import --import
case "${1:-all}" in
  all|smoke|source)
    run media res://tests/media_wiring.tscn
    run forms res://tests/chthonic_wiring.tscn
    run patrol res://tools/check_search.tscn
    run shelter res://tools/check_shelter.tscn
    run unease res://tools/check_unease.tscn
    run draft res://tools/check_draft.tscn
    run release --verbose res://tools/check_release.tscn
    run flow res://tests/flow_runner.tscn
    if [[ "${1:-all}" != source ]]; then
      mkdir -p build/windows
      run export --export-pack 'Windows Desktop' build/windows/alpha-0.2.pck
      python3 tools/check_pck.py build/windows/alpha-0.2.pck
    fi
    ;;
  units|playthrough) ;;
  *) echo "Expected all, smoke, source, units or playthrough" >&2 ; exit 2 ;;
esac
if [[ "${1:-all}" == all || "${1:-all}" == units ]]; then
  run units res://tests/test_runner.tscn
fi
if [[ "${1:-all}" == all || "${1:-all}" == playthrough ]]; then
  run playthrough --verbose res://tests/playthrough_runner.tscn
fi
