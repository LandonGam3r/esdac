#!/bin/sh
# Builds the Windows release: tools/release.sh outdir. GODOT=path to Godot 4.8. Libraries must be built first (see docs/MAINTENANCE.md).
set -e; cd "$(dirname "$0")/.."; tools/test_game.sh >/tmp/ww2_release_test.txt 2>&1 || { tail -20 /tmp/ww2_release_test.txt; echo "Tests failed: no release."; exit 1; }
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot); O=$1/WW2-Flight-Test-Bed-$V; rm -rf "$O"; mkdir -p "$O"
${GODOT:-godot} --headless --path game --export-release Windows "$O/WW2FlightTestBed.exe" 2>&1 | grep -iE "error|warn" || true
sed 's/$/\r/' docs/PLAYER.txt > "$O/READ ME.txt"; cp docs/LICENCES.txt "$O/"; cp docs/start-direct3d12.bat "$O/Start with Direct3D 12.bat"; cp docs/train-pilots.bat "$O/Train the enemy pilots.bat"; cp ${TRAINER:-../tools/bw/train_pilots.exe} "$O/"; cp game/pilots/trained.txt "$O/pilot.txt"; ls -la "$O"; (cd "$1" && rm -f "WW2-Flight-Test-Bed-$V.zip" && zip -qr9 "WW2-Flight-Test-Bed-$V.zip" "WW2-Flight-Test-Bed-$V"); ls -la "$1"/*.zip
