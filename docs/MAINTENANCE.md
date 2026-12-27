# Phase 7: Maintenance

**Before every release**
1. `node --test tests/*.test.js` is green.
2. `node tools/bench.js --write` has refreshed the flight-test table.
3. Version raised in package.json, core/flightmodel.js and app/main.js; CHANGELOG.md updated.
4. If saved settings changed shape: raise `SCHEMA`, add one migration step, add a test. Never edit an old step.
5. Keep the previous version's zip. That is the rollback; settings from newer versions load safely in older ones from 0.1.0 on.

**Support matrix**

| Depends on | Now | Watch for |
|---|---|---|
| Browser: WebGL 2, Gamepad, Web Audio | Current Chrome, Edge, Firefox | WebGL changes; gamepad access inside embedded pages |
| Node (tests only) | 22 | End-of-life dates: endoflife.date |
| Web font | Barlow Semi Condensed, optional | Falls back to Arial |
| Libraries | None | |
| Godot and godot-cpp | 4.8, pinned together | Upgrade as its own mini-project (adr/004) |
| Windows | 10 and 11, 64-bit, Vulkan driver | Driver support for older cards such as the GTX 970; new versions of Windows |
| llvm-mingw (Windows library) | 20261215 | Only needed to rebuild |

**Joysticks:** native/gd/sticks.hpp reads DirectInput 8, which Microsoft keeps for compatibility but no longer develops. If a future Windows drops it, Controls.poll() falls back to Godot's own support by itself.

**Signals that something is wrong:** the "simulation broke" screen, a failed flight test, or frame time in the copied flight log above 17 ms.

**Rhythm:** before each release, plus a check twice a year.

## Native version

**Before every release**
1. `tools/test_native.sh` (flight, guns, damage, AI, parity) and `GODOT=... tools/test_game.sh` (settings and every mode) are green.
2. Version raised in game/project.godot, game/scripts/main.gd and native/gd/sim.cpp; CHANGELOG.md updated.
3. If settings changed shape: raise `SCHEMA` in settings.gd, add one step to `_migrate`, add a test.
4. Build both libraries, then `tools/release.sh outdir`. Keep the previous zip: that is the rollback.
5. `tools/shoot.sh` makes pictures of any scene; compare them with the last release.

**Trained pilots:** game/pilots/trained.txt starts with `ww2pilot1` and the number of values. Changing `Brain` or the inputs in ai.hpp makes old pilots wrong: raise the name to `ww2pilot2`, train again, and let the game refuse the old file. After any change to flight or damage, run `train_pilots test game/pilots/trained.txt 400`: a pilot is only as good as the physics it learned in.

**Discord:** the presence uses Discord's local pipe. Keep an eye on the length limit of 128 characters a line, the limit of one update in 15 seconds, and the names in tools/cards.py, which must match `Presence.PICTURE`.

**Rebuild**

| Part | Command |
|---|---|
| Library | `cmake -S native -B build -DGODOT_CPP=...` (Windows from Linux: add `-DCMAKE_TOOLCHAIN_FILE=native/mingw.cmake`), then `cmake --build build` |
| Parts | `node tools/gen_data.js; node tools/gen_parts.js`, then rebuild the library |
| Models | `python3 tools/models/p51_shape.py`, `p51_paint.py`, `cockpit.py`, `make_scenery.py`, then `godot --headless --path game -s res://tools/build_meshes.gd` |
| Land | `gcc` build of tools/world/erode.c, `make_world.py`, `make_airfield.py` |

**Discord:** native/gd/discord.hpp speaks to the Discord program over its local pipe (documented by Discord as RPC over IPC). No library. The application ID is typed into Settings, or built in as `APP_ID` in presence.gd. If Discord changes the pipe, only that file changes.

**After a crash:** flight-log.txt says "the last session stopped without closing" with the last mark. Windows keeps a dump in %LOCALAPPDATA%\CrashDumps. 2026-12-27, 0.3.0: device lost in the NVIDIA driver, 20 s into a fight, with the OBS and Bandicam hooks loaded; cause not proven.

**Inside model:** `python3 tools/models/p51_inside.py`, then build_meshes.gd. Close pictures: game/tools/studio.tscn.

**Signals that something is wrong:** the message "The simulation lost its footing", "sound gaps" above 0 or a middle frame time above 17 ms in flight-log.txt, or errors in the logs folder.
