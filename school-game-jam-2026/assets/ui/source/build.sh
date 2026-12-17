#!/bin/sh
# Rebuild every UI icon from scratch: textures (Pillow) -> 3D renders (Blender) -> framed tiles (Pillow).
# Usage: sh build.sh <ui_out_dir> [blender_binary]
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${1:?usage: sh build.sh <ui_out_dir> [blender_binary]}
B=${2:-/Applications/Blender.app/Contents/MacOS/Blender}
W=$(mktemp -d)
python3 "$HERE/tex.py" "$W/tex"
"$B" -b --factory-startup --python-exit-code 1 --python "$HERE/items.py" -- "$W/renders" "$W/tex" > "$W/blender.log" 2>&1 \
  || { tail -30 "$W/blender.log"; exit 1; }
python3 "$HERE/compose.py" "$W/renders" "$OUT"
rm -rf "$W"
