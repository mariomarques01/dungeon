#!/usr/bin/env bash
# Runs the five suites side by side, each with a fresh profile: a reused one hides failures.
# --fixed-fps lets the game clock run as fast as the machine allows.
set -uo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
godot=$("$root/scripts/dev/godot.sh") || exit 1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ ! -d "$root/godot/.godot/imported" ]; then
 echo "Importing the project (first run)..."
 XDG_DATA_HOME="$work/import" timeout 600 "$godot" --headless --path "$root/godot" --editor --import >"$work/import.log" 2>&1 || { tail -20 "$work/import.log"; exit 1; }
fi
suites="rules fx actions match cloud"
for suite in $suites; do
 (
  mkdir -p "$work/$suite"
  XDG_DATA_HOME="$work/$suite" timeout 300 "$godot" --headless --fixed-fps 60 --path "$root/godot" --script "$root/tests/tavern_$suite.gd" >"$work/$suite.log" 2>&1
  echo $? >"$work/$suite.code"
 ) &
done
wait
failed=0
for suite in $suites; do
 code=$(cat "$work/$suite.code")
 # A script error can leave the exit code at zero.
 if [ "$code" = 0 ] && ! grep -q "SCRIPT ERROR" "$work/$suite.log"; then echo "ok    $suite"
 else
  failed=1
  echo "FAIL  $suite (exit $code)"
  grep -A4 "ERROR" "$work/$suite.log" | grep -v "leaked\|still in use\|core/" | head -40
 fi
done
exit $failed
