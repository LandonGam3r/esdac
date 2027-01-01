#!/bin/sh
# The whole game without a screen: settings, then a flight in every mode. GODOT=path to Godot 4.8
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; bad=0
python3 tools/models/check_skin.py | tail -1; python3 tools/models/check_skin.py >/dev/null || bad=1
$G --headless --path game -s res://tools/test_settings.gd 2>&1 | grep -E "ok  |FAIL|failed|SCRIPT" ; $G --headless --path game -s res://tools/test_settings.gd >/dev/null 2>&1 || bad=1
GODOT=$G tools/test_clips.sh || bad=1
timeout 120 $G --headless --path game -s res://tools/test_start.gd 2>&1 | grep -E 'ok  |FAIL|failed|SCRIPT' | tee /tmp/start-test.txt; grep -q 'start: 0 failed' /tmp/start-test.txt || bad=1
timeout 300 $G --headless --path game -s res://tools/test_replay.gd > /tmp/replay-test.txt 2>&1; grep -E "ok  |FAIL|SCRIPT" /tmp/replay-test.txt; grep -qE "FAIL|SCRIPT ERROR" /tmp/replay-test.txt && bad=1; grep -q "ok  " /tmp/replay-test.txt || bad=1
timeout 400 $G --headless --path game --fixed-fps 60 -s res://tools/test_play.gd > /tmp/play-test.txt 2>&1; grep -E "ok  |FAIL|SCRIPT|Checked" /tmp/play-test.txt; grep -qE "FAIL|SCRIPT ERROR" /tmp/play-test.txt && bad=1; grep -q "play: 0 failed" /tmp/play-test.txt || bad=1
timeout 300 $G --headless --path game --fixed-fps 60 -s res://tools/test_hangar.gd > /tmp/hangar-test.txt 2>&1; grep -E "ok  |FAIL|SCRIPT" /tmp/hangar-test.txt; grep -qE "FAIL|SCRIPT ERROR" /tmp/hangar-test.txt && bad=1; grep -q "hangar: 0 failed" /tmp/hangar-test.txt || bad=1
timeout 200 $G --headless --path game -s res://tools/test_together.gd > /tmp/together-test.txt 2>&1; grep -E "ok  |FAIL|SCRIPT" /tmp/together-test.txt; grep -qE "FAIL|SCRIPT ERROR" /tmp/together-test.txt && bad=1; grep -q "together: 0 failed" /tmp/together-test.txt || bad=1
for t in book air arena; do timeout 300 $G --headless --path game --fixed-fps 60 -s res://tools/test_$t.gd > /tmp/$t-test.txt 2>&1; grep -E "ok  |FAIL|SCRIPT" /tmp/$t-test.txt; grep -qE "FAIL|SCRIPT ERROR" /tmp/$t-test.txt && bad=1; grep -q "$t: 0 failed" /tmp/$t-test.txt || bad=1; done
out=$($G --headless --path game --fixed-fps 60 -- "seq=mode=menu page=main frames=60 / mode=menu page=sticks frames=30 / mode=menu page=options frames=30 / mode=menu page=profile frames=30 / mode=free map=1 weather=3 frames=30 / mode=free cut=4 frames=30 / mode=free cut=5 wound=1:0.6 frames=60 / mode=menu page=fight frames=30 / mode=menu page=keys frames=30 / mode=menu page=discord frames=30 / mode=menu page=squadron frames=30 / mode=runway throttle=1 frames=2100 / mode=free frames=600 / mode=fight auto=0.9 enemies=0 allies=0 skill=0 frames=7200 / mode=fight auto=0.9 enemies=4 allies=3 frames=3600 / mode=fight cut=1 auto=0.9 hurt=12 frames=300 / mode=free cut=2 sys=coolant:1,oil:1,cyl3:1 frames=300 / mode=free cut=3 frames=300 / mode=free tear=60,61,258 view=1 frames=60 / mode=free break=0,0,1,1 view=1 frames=2400" 2>&1)
echo "$out" | grep -E "TEST|SCRIPT|at: .*gd|^ERROR" | uniq -c
echo "$out" | grep -qE "SCRIPT ERROR|^ERROR" && bad=1; [ "$(echo "$out" | grep -c TEST)" = 20 ] || bad=1
echo "$out" | grep "mode=runway" | grep -q "crashed=0" || bad=1; echo "$out" | grep "mode=free" | tail -1 | grep -q "crashed=[1-9]" || bad=1
# the Bf 109 K-4 in every kind of flight, whole, shot up, torn and looked into
out=$($G --headless --path game --fixed-fps 60 -- "seq=mode=runway plane=1 throttle=1 frames=1500 / mode=free plane=1 view=0 fire=1 frames=600 / mode=free plane=1 cut=1 frames=60 / mode=free plane=1 cut=2 frames=60 / mode=free plane=1 cut=3 frames=60 / mode=free plane=1 hurt=12 tear=58,59,76 frames=300 / mode=free plane=1 break=0,0,1,2 frames=300 / mode=fight plane=1 foe=0 auto=0.9 enemies=3 allies=2 skill=2 frames=3600 / mode=fight plane=0 foe=1 auto=0.9 enemies=3 allies=2 skill=2 frames=3600 / mode=arena arena_a=0 arena_b=1 arena_side=3 frames=3600 / mode=fight plane=1 foe=1 auto=0.9 frames=900 do=replay" 2>&1); echo "$out" | grep -E "TEST|SCRIPT|at: .*gd|^ERROR" | uniq -c; echo "$out" | grep -qE "SCRIPT ERROR|^ERROR" && bad=1; [ "$(echo "$out" | grep -c TEST)" = 11 ] || bad=1; echo "$out" | grep "mode=runway" | grep -q "crashed=0" || bad=1
# a normal start, as a player does it: once clean and once after a failed start. Uses a throw-away home folder
export HOME=$(mktemp -d) XDG_DATA_HOME= XDG_CONFIG_HOME=; U="$HOME/.local/share/Godot/app_userdata/WW2 Flight Test Bed"; mkdir -p "$U"
for k in clean after-crash; do
  [ $k = after-crash ] && echo "earlier, version x, menu (starting, 1 frames drawn), view 2" > "$U/running.txt"
  timeout 14 $G --headless --path game > "$HOME/$k.txt" 2>&1; if grep -qE "SCRIPT ERROR|^ERROR" "$HOME/$k.txt"; then echo "normal start ($k): FAIL"; grep -E "ERROR|at:" "$HOME/$k.txt" | head -4; bad=1; else echo "normal start ($k): ok"; fi
done
grep -q "safe start" "$U/flight-log.txt" || { echo "safe start: FAIL"; bad=1; }
[ $bad = 0 ] && echo "GAME TESTS PASS" || { echo "GAME TESTS FAIL"; exit 1; }
