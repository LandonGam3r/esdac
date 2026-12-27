#!/bin/sh
# Draws the logo of this version from the model: tools/logo.sh [version]. Writes media/logo.png and keeps media/logos/VERSION.png
cd "$(dirname "$0")/.."; V=${1:-$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)}; mkdir -p media/logos; O="$PWD/media/logos/$V.png"; rm -f "$O"
timeout 400 ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution 1024x1024 res://tools/logo.tscn -- "$O" "$V" 2>&1 | grep -E "SCRIPT|ERROR|at: .*gd|^logo"; [ -s "$O" ] && cp "$O" media/logo.png
# The moving intro, from the same model
F=$(mktemp -d); timeout 1500 ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution 400x400 res://tools/logo.tscn -- "$F" "$V" 2>&1 | grep -E "SCRIPT|ERROR"; python3 tools/intro.py "$F" media/intro.gif; rm -rf "$F"
