#!/usr/bin/env bash
# Prints the path of the Godot binary used by the project, downloading it once if needed.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
version=$(sed -n "s/^ *GODOT_VERSION: *['\"]\{0,1\}\([0-9.]*\).*/\1/p" "$root/.github/workflows/pages.yml" | head -1)
if [ -n "${GODOT:-}" ]; then echo "$GODOT"; exit; fi
if command -v godot >/dev/null && [[ "$(godot --version)" == "$version"* ]]; then command -v godot; exit; fi
home="${XDG_CACHE_HOME:-$HOME/.cache}/dungeon-godot/$version"
if [ ! -x "$home/godot" ]; then
 mkdir -p "$home"
 name="Godot_v${version}-stable_linux.x86_64"
 curl -fsSL --retry 3 "https://github.com/godotengine/godot/releases/download/${version}-stable/$name.zip" -o "$home/godot.zip"
 unzip -qo "$home/godot.zip" -d "$home"
 mv "$home/$name" "$home/godot"
 chmod +x "$home/godot"
 rm "$home/godot.zip"
fi
echo "$home/godot"
