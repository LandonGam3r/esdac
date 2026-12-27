#!/bin/sh
# Draws the logo of this version from the model: tools/logo.sh [version]. Writes media/logo.png and keeps media/logos/VERSION.png
cd "$(dirname "$0")/.."; V=${1:-$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)}; mkdir -p media/logos; O="$PWD/media/logos/$V.png"; rm -f "$O"
timeout 400 ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution 1024x1024 res://tools/logo.tscn -- "$O" "$V" 2>&1 | grep -E "SCRIPT|ERROR|at: .*gd|^logo"; [ -s "$O" ] && cp "$O" media/logo.png
# The app icon
T=$(mktemp -u).png; timeout 400 ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution 1024x1024 res://tools/icon.tscn -- "$T" 2>&1 | grep -E "SCRIPT|ERROR"; python3 tools/icon.py "$T"; rm -f "$T"
# The moving intro, from the same model
F=$(mktemp -d); timeout 2400 ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution 400x400 res://tools/intro.tscn -- "$F" 2>&1 | grep -E "SCRIPT|ERROR"; python3 tools/intro.py "$F" media/intro.gif; rm -rf "$F"
