# Phase 7: Maintenance

**A second aircraft:** every change to the model script, the display or the clips must work for both types. `tools/test_game.sh` flies the K-4 in eleven scenes. Shape of the K-4: `python3 tools/models/bf109_mesh.py`, then build_meshes.gd and an import. `native/tools/fingerprint.cpp` proves that the P-51 did not change.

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

**Download on GitHub:** after `tools/release.sh`, `tools/publish.sh outdir` puts the unpacked game on the branch `download`, as one commit without history. GitHub packs that branch as a zip by itself; the link in the README never changes. GitHub refuses files above 100 MB: the land has its own file for that reason, and ESDAC.exe is just below the limit (99.7 MB), so look at its size when Godot is updated.

**Squadron:** the first line of squadron.txt holds the version and the number of values in a brain. Changing `Brain` or its inputs: raise `Squadron::VERSION` and write a conversion, or old squadrons are refused and kept as squadron-old.txt. A release never replaces a player's squadron. After changes to flight or damage, run `train_pilots rank game/pilots/squadron.txt 200`.

**GitHub:** Discord pictures are read from `media/` on the main branch (`Presence.MEDIA`). Renaming the repository or folder breaks them in released versions. GitHub keeps copies for minutes, so it suits fixed pictures, not a live feed.

**Live card server:** server/live-card.mjs draws a PNG from the web address (2 ms of processor time, 3 KB, no storage, no secrets, no libraries). Either paste it into a Cloudflare Worker, or run `node server/live-card.mjs 8080` behind an https address. Anyone who knows the address can ask it for pictures; it can do nothing else. Tests: tests/live-card.test.mjs.

**Engine start:** native/core/start.hpp. The switches are bits in `Controls::sw`, repeated in game/scripts/switches.gd: change both. They are part of the replay record, so a new bit needs no new format up to bit 15. Tests: `starting()` in native/tests, game/tools/test_start.gd. The browser version keeps the older, simpler propeller; it is only the reference for the flight formulas.

**Live clips:** game/scripts/clips.gd (camera, director, upload), webp.gd (the file), server/live-card.mjs (the server). Aircraft and effects of the present are on layer 2, those of the past on layer 4: whatever is added to an aircraft while flying needs `Clips.mark`. Cloudflare set-up: a Worker with the server file pasted in, and a KV storage bound to it as `CLIPS`. Free limits (December 2026): 1,000 writes a day, so about 4 hours of continuous clips; 100,000 reads. The game makes its own key; the server keeps only its SHA-256 as the entry `owner`. New PC or lost settings: delete `owner` in the KV storage, wait a minute, and press Test in the game. Never put an address or key in the repository. Tests: tests/clip-server.test.mjs, tools/test_clips.sh (whole route on this PC). Pictures: `tools/shoot.sh "mode=fight auto=1 clips=2 frames=600"` leaves clips in the folder clips of the user data; `clevel=0..2` tests the cheaper settings.

**Version number:** project.godot, export_presets.cfg (twice), presence.gd, sim.cpp, package.json, PLAYER.txt, CHANGELOG.md.

**Every release that changes what the aircraft looks like, inside or out:** add new groups of parts to `drops` in game/tools/intro.gd (a new mesh does not show up by itself), run `tools/logo.sh` to the end, look at the frames, and commit media/intro.gif with the release. Discord shows it when the game starts.

**Logo and intro:** `tools/logo.sh` draws the logo of the version and the moving intro (media/intro.gif, 320 x 320, about 1 MB, 15 pictures a second; needs the Montserrat font and about 10 minutes without a graphics card). The intro uses the models as they are, so better parts show up by themselves. A new kind of part has to be added to the list of drops, and a new act to `BEATS`, in game/tools/intro.gd. The round is game/tools/round50.gd; release.sh runs it. Then push, so that Discord shows it.

**Discord:** the presence uses Discord's local pipe. Keep an eye on the length limit of 128 characters a line, the limit of one update in 15 seconds, and the names in tools/cards.py, which must match `Presence.PICTURE`.

**Rebuild**

| Part | Command |
|---|---|
| Library | `cmake -S native -B build -DGODOT_CPP=...` (Windows from Linux: add `-DCMAKE_TOOLCHAIN_FILE=native/mingw.cmake`), then `cmake --build build` |
| Parts | `node tools/gen_data.js; node tools/gen_parts.js; node tools/gen_parts109.js`, then rebuild the library |
| Models | `python3 tools/models/p51_shape.py`, `p51_paint.py`, `cockpit.py`, `make_scenery.py`, then `godot --headless --path game -s res://tools/build_meshes.gd` |
| Measurements | `g++ -std=c++17 -O2 native/tools/measure.cpp -o measure -pthread` flies the roll test of the reports |
| Land | `gcc` build of tools/world/erode.c, `make_world.py`, `make_airfield.py` |

**Discord:** native/gd/discord.hpp speaks to the Discord program over its local pipe (documented by Discord as RPC over IPC). No library. The application ID is typed into Settings, or built in as `APP_ID` in presence.gd. If Discord changes the pipe, only that file changes.

**After a crash:** flight-log.txt says "the last session stopped without closing" with the last mark. Windows keeps a dump in %LOCALAPPDATA%\CrashDumps. 2026-12-27, 0.3.0: device lost in the NVIDIA driver, 20 s into a fight, with the OBS and Bandicam hooks loaded; cause not proven.

**Inside model:** `python3 tools/models/p51_inside.py`, then build_meshes.gd. Close pictures: game/tools/studio.tscn. For the K-4: `bf109_mesh.py`, `k4_inside.py`, then build_meshes.gd.

**Signals that something is wrong:** the message "The simulation lost its footing", "sound gaps" above 0 or a middle frame time above 17 ms in flight-log.txt, or errors in the logs folder.

## Multiplayer
- The game version is also in `native/core/version.hpp`. Players must have the same version; the host refuses others with the reason.
- Raise `PROTOCOL` in `native/core/net.hpp` with every change to a message.
- New state that others must see goes into `State` (moves all the time) or `Cond` (changes now and then).
- `tools/test_native.sh` also runs `native/tests/net_tests.cpp`. Try a build with `-fsanitize=address,undefined` after every change that reads packets.
- Addresses may only be handled in `native/net/udp.hpp`, and never written.
- `native/experiments/server_load.cpp` measures what the dedicated server needs.
- The join page is part of server/live-card.mjs. After a change, paste the file into the Worker again. Its links point to docs/TECHNICAL.md: do not move that file.

## Weather and body
- `Sky::Params` travels over the network: a change there means a new `PROTOCOL`.
- The figures of the body are compared with published ranges in native/tests (people). Change a figure and the test together, with the source in the comment.

## Security, before every release
- `tools/release.sh` writes SHA256SUMS.txt in the project folder: commit it with the release.
- Look for new releases of Godot, godot-cpp and llvm-mingw. Go through the table of open points in docs/SECURITY.md.
- Never write an address, a key or how players are recognised into a log or a document.
