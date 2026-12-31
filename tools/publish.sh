#!/bin/sh
# Puts the unpacked release on the branch `download`, one commit without history. GitHub offers that branch as a zip. tools/publish.sh outdir
set -e; cd "$(dirname "$0")/.."; V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot); S=$1/ESDAC-$V; [ -f "$S/ESDAC.exe" ]; R=$(git remote get-url origin); F=$(git rev-parse --show-object-format); W=$(mktemp -d)
for f in "$S"/*; do [ "$(stat -c %s "$f")" -lt 104857600 ] || { echo "$f is above the 100 MB of GitHub"; exit 1; }; done
cp "$S"/* "$W/"; (cd "$W" && sha256sum *.exe *.dll *.pck > SHA256SUMS.txt); N=$(git config user.name); M=$(git config user.email); cd "$W"
git init -q --object-format="$F" -b download; git config user.name "$N"; git config user.email "$M"; git config core.autocrlf false; git add -A; git commit -q -m "E.S.D.A.C. $V for Windows

Co-Authored-By: Claude <noreply@anthropic.com>"
git remote add origin "$R"; git push -f origin download; cd /; rm -rf "$W"
