#!/usr/bin/env bash
# Contact sheet of one move, frame by frame (60 per second), to look at an effect.
# Usage: capture.sh [--wide] OUT_DIR move:frame,frame,... [move:...]
# Moves: attack kill hero summon legend bolt idle, or card.ID to play any card.
# Example: capture.sh /tmp/shots kill:14,22,30,44 card.frost:10,24,40
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
godot=$("$root/scripts/dev/godot.sh")
size=540x1000
if [ "${1:-}" = --wide ]; then size=1280x720; shift; fi
out=$(mkdir -p "$1" && cd "$1" && pwd); shift
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for request in "$@"; do
 move=${request%%:*}
 file="$out/$move-$size.png"
 rm -f "$file"
 (XDG_DATA_HOME="$work/$move" MOVE=$move FRAMES=${request#*:} OUT="$file" timeout 100 xvfb-run -a -s "-screen 0 1400x1100x24" \
  "$godot" --path "$root/godot" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution $size \
  --script "$root/scripts/dev/capture.gd" >"$work/$move.log" 2>&1 || true
 if [ -s "$file" ]; then echo "$file"; else echo "FAIL $move"; grep -A4 "SCRIPT ERROR\|SHADER ERROR\|Unknown" "$work/$move.log" | head -20; fi) &
done
wait
