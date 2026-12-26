#!/bin/sh
# Builds the Windows release: tools/release.sh outdir. GODOT=path to Godot 4.8. Libraries must be built first (see docs/MAINTENANCE.md).
set -e; cd "$(dirname "$0")/.."; V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot); O=$1/WW2-Flight-Test-Bed-$V; rm -rf "$O"; mkdir -p "$O"
${GODOT:-godot} --headless --path game --export-release Windows "$O/WW2FlightTestBed.exe" 2>&1 | grep -iE "error|warn" || true
cp docs/PLAYER.txt "$O/READ ME.txt"; cp docs/LICENCES.txt "$O/"; ls -la "$O"; (cd "$1" && rm -f "WW2-Flight-Test-Bed-$V.zip" && zip -qr9 "WW2-Flight-Test-Bed-$V.zip" "WW2-Flight-Test-Bed-$V"); ls -la "$1"/*.zip
