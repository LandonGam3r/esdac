# WW2 flight simulator

**Native version (0.2.0, main line):** open `game/project.godot` in Godot 4.8, or build a release with `tools/release.sh`. Tests: `tools/test_native.sh`, `tools/test_game.sh`. See docs/MAINTENANCE.md.

# Browser version (0.1.0, physics reference)

Open `index.html` in Chrome, Edge or Firefox. Nothing needs installing. Joysticks work best this way.

| Command (needs Node 22) | What it does |
|---|---|
| `node --test tests/*.test.js` | Runs all tests |
| `node tools/bench.js` | Flies the P-51D through its flight tests |
| `node tools/bench.js --write` | Also refreshes the saved results |

Start with `docs/01-plan.md`. Flight-test results are in `docs/PERFORMANCE.md`.
