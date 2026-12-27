#!/bin/sh
# Pictures of the running game in one go: tools/shoot.sh "mode=fight skip=20 view=1 shot=/tmp/a.jpg / mode=runway shot=/tmp/b.jpg"
cd "$(dirname "$0")/.."; timeout ${T:-590} ${GODOT_RENDER:-../tools/gd.sh} --path game --resolution ${RES:-1100x620} --fixed-fps 30 -- "seq=$1" 2>&1 | grep -E "TEST|SCRIPT|SHADER ERROR|at: .*gd" | uniq -c | head -40
