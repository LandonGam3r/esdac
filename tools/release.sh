#!/bin/sh
# Builds the Windows release: tools/release.sh outdir. GODOT=path to Godot 4.8. Libraries must be built first (see docs/MAINTENANCE.md).
set -e; cd "$(dirname "$0")/.."; tools/test_game.sh >/tmp/ww2_release_test.txt 2>&1 || { tail -20 /tmp/ww2_release_test.txt; echo "Tests failed: no release."; exit 1; }
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot); O=$1/ESDAC-$V; [ -s media/logos/$V.png ] || tools/logo.sh $V; rm -rf "$O"; mkdir -p "$O"
${GODOT:-godot} --headless --path game --export-release Windows "$O/ESDAC.exe" 2>&1 | grep -iE "error|warn" || true
${GODOT:-godot} --headless --path game --export-pack Land "$O/ESDAC-land.pck" 2>&1 | grep -iE "error|warn" || true
sed 's/$/\r/' docs/PLAYER.txt > "$O/READ ME.txt"; cp docs/LICENCES.txt "$O/"; cp LICENSE "$O/LICENSE.txt"; cp docs/start-vulkan.bat "$O/Start with Vulkan.bat"; cp media/icon.png "$O/icon.png"; cp media/logo.png "$O/logo.png"; cp "${ESDAC_SERVER:-../tools/bw/esdac_server.exe}" "$O/esdac-server.exe"; ls -la "$O"; (cd "$1" && rm -f "ESDAC-$V.zip" && zip -qr9 "ESDAC-$V.zip" "ESDAC-$V"); ls -la "$1"/*.zip
(cd "$1" && sha256sum "ESDAC-$V.zip" && cd "ESDAC-$V" && sha256sum ESDAC.exe esdac-server.exe *.dll *.pck 2>/dev/null) > SHA256SUMS.txt; cat SHA256SUMS.txt
