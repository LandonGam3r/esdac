#!/bin/sh
# Live clips from end to end with the real server file, on this PC. GODOT=path to Godot 4.8
cd "$(dirname "$0")/.."; node server/live-card.mjs 8097 & P=$!; sleep 1
CLIP_HOST=http://127.0.0.1:8097 timeout 90 ${GODOT:-godot} --headless --path game -s res://tools/test_clips.gd 2>&1 | grep -E "ok  |FAIL|failed|SCRIPT|at:|FILE" | tee /tmp/clips-test.txt; kill $P
grep -q "clips: 0 failed" /tmp/clips-test.txt && ! grep -q "SCRIPT ERROR" /tmp/clips-test.txt
