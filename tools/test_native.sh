#!/bin/sh
set -e
cd "$(dirname "$0")/.."
node tools/gen_data.js; node tools/gen_parts.js; node tools/gen_parts109.js
g++ -std=c++17 -O3 -march=native -Wno-misleading-indentation native/tests/tests.cpp -o /tmp/ww2_tests -pthread
/tmp/ww2_tests "$@"
g++ -std=c++17 -O3 -Wno-misleading-indentation native/tests/net_tests.cpp -o /tmp/ww2_net_tests && /tmp/ww2_net_tests
