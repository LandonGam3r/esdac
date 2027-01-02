# Phase 2: Requirements (milestones 0 to 2)

| Id | Requirement | Priority | Checked by |
|---|---|---|---|
| FR-1 | Speed within 3%, climb within 10%, stall within 5% of published figures | Must | tests/core.test.js |
| FR-2 | Take off, fly, stall and land under one set of physics | Must | tests/assist.test.js |
| FR-3 | Keyboard, mouse, touch and joystick control | Must | browser test; joystick by LandonGam3r |
| FR-4 | Flight help that can be switched off | Must | tests/assist.test.js |
| FR-5 | Cockpit, chase and fly-by views | Should | browser test |
| FR-6 | Flight log that can be copied and sent to Claude | Must | browser test |
| NFR-1 | 60 frames a second at 1080p on a GTX 970 | Should | LandonGam3r, not yet measured |
| NFR-2 | Physics always run at 240 steps a second, whatever the frame rate | Must | app/main.js |
| NFR-3 | No accounts, no data leaves the computer | Must | no network calls except the web font |
| UP-1 | Settings from every older version keep working | Must | tests/app.test.js |
| UP-2 | Works without any third-party library | Must | index.html |
| UP-3 | Current Chrome, Edge and Firefox with WebGL 2 | Must | MAINTENANCE.md |

# Phase 2: Requirements for 0.2.0 (milestones 3 to 5)

| Id | Requirement | Priority | Checked by |
|---|---|---|---|
| FR-7 | C++ physics gives the same flight as the measured JavaScript model | Must | native/tests/parity.cpp |
| FR-8 | Bullets have real travel time and drop; each round damages the part it hits | Must | native/tests |
| FR-9 | Damaged or lost sections change lift, drag and control through the normal physics | Must | native/tests |
| FR-10 | AI pilots only move the stick, rudder and throttle, with four skill levels | Must | native/tests |
| FR-11 | Any joystick axis or button can be assigned; several devices at once | Must | settings test; hardware by LandonGam3r |
| FR-12 | Working cockpit instruments, gunsight, four views | Must | tools/shoot.sh pictures |
| FR-13 | Flight log with frame times | Must | tools/test_game.sh |
| FR-14 | Engine, fluids and airframe are simulated from their own physics and checked against measured figures | Must | native/tests, docs/05-inside.md |
| FR-15 | The player can see those parts move and work in flight | Must | tools/test_game.sh, game/tools/studio.tscn |
| FR-16 | Discord shows mode, score, height and speed; can be switched off; sends nothing without an ID | Should | settings test, tried against a stand-in |
| FR-17 | Every key and mouse button can be changed; a key never does two things; choices survive an update | Must | game/tools/test_settings.gd |
| FR-18 | Time can run up to 1000 times slower, with the engine at its true crank angle | Must | tools/test_game.sh |
| FR-19 | A replay is the same flight again, to the last bit, and can be inspected with every view | Must | game/tools/test_replay.gd |
| FR-20 | Discord shows pages of telemetry, named manoeuvres and looked-ahead numbers; the game measures how good looking ahead is | Should | game/tools/test_settings.gd, native/tests |
| FR-21 | Computer pilots can learn by fighting; the player chooses rules or trained, and can train further | Should | native/tools/train.cpp, docs/06-learning.md |
| FR-22 | Joystick buttons and hat directions can do every action | Must | game/tools/test_settings.gd |
| FR-23 | Moving parts are shown at their real speed; slow motion gives a sharp picture | Must | game/tools/test_play.gd, studio pictures |
| FR-24 | Learning pilots have a name, record and own skill; they train inside the game without costing frame rate | Must | native/tests, flight log |
| FR-25 | Discord shows the version, the opposing pilot and the squadron | Should | game/tools/test_settings.gd |
| FR-26 | After a graphics crash the next start uses the other driver | Must | by reading; to be confirmed on the PC |
| FR-27 | The Discord picture can show the moment itself, without storing files or secrets | Could | tests/live-card.test.mjs |
| FR-28 | An undamaged computer pilot does not fly into the ground | Must | native/tests |
| FR-29 | The structure of the wing follows the factory drawings: rib stations, webs, rivets | Must | native/tests, docs/04-p51-sources.md |
| FR-30 | The presence opens with a moving intro in its first updates | Should | game/tools/test_settings.gd |
| FR-34 | The intro plays three times in the menu after the start; a flight ends it | Must | game/tools/test_settings.gd |
| FR-31 | Roll follows wartime measurements | Must | native/tests |
| FR-32 | The propeller lever follows the throttle by the book, unless the player takes it over or turns this off | Should | game/tools/test_settings.gd |
| FR-33 | The tone of the engine changes with its load, not only its loudness | Must | native/tests |
| FR-34 | The presence can show clips of the flight, made by the game: highlights or continuous | Could | tools/test_clips.sh, filmed test flights |
| FR-35 | Only the owner can put clips on the server; the key is not shown, logged or published | Must | tests/clip-server.test.mjs, tools/test_clips.sh |
| FR-36 | The engine starts and stops by its real steps, automatically or by hand, and a replay shows the same start | Should | native/tests, game/tools/test_start.gd |
| FR-37 | Loss of electric power or engine oil pressure has its real effects on blower, guns, pumps and propeller | Should | native/tests |
| FR-38 | Every sound follows from the state of the simulation; no recordings | Should | native/tests (noises), listening by LandonGam3r |
| FR-39 | With help on, the aircraft keeps its heading on the take-off run within 5 degrees, whatever the feet or a side wind do, and the rudder never jumps | Must | native/tests (takeoff) |
| FR-40 | Rudder, roll and pull follow wartime measurements where they exist; the rest is marked as an estimate in data/p51d.js | Must | native/tests (sideslip, answers) |
| FR-41 | The help recovers from a spin | Should | native/tests (spin) |
| FR-42 | A late clip never makes a queue: one upload at a time, the newest first, with its times in the log | Must | tools/test_clips.sh |
| FR-43 | Continuous clips leave no gaps while the aircraft moves or its engine runs | Must | take-off run in game, flight log |
| FR-44 | Clips and replays show the inside layer that was open at that moment | Must | game/tools/test_play.gd, filmed test flights |
| FR-45 | The tail has its own elements on the real rib stations; the tailplane is unhurt at 5,570 lb and fails between 7,900 and 9,000 | Must | native/tests (tail) |
| FR-46 | Clips keep their pace in slow motion, in a replay and while it is halted | Must | game/tools/test_play.gd |
| FR-47 | The engine mount carries weight, torque and gyroscopic load; whole it holds 11 to 17 g, with a side gone level flight goes on | Must | native/tests (mounts) |
| FR-48 | Each control cable only pulls its own way; a cut trim cable leaves the tab where it was | Must | native/tests (cables) |
| FR-49 | A clip is fetched once by the game before Discord hears of it | Should | game/tools/test_clips.gd |
| FR-50 | The aircraft rests on its shock struts with 10 to 13.5 cm pressed in, lands unhurt at 3 m/s and breaks a leg before 6.5 | Must | native/tests (legs) |
| FR-51 | Nose and intake follow drawing 102-00009 within the fit to 102-00006 (0.1 in) | Should | tools/models/p51_lines.py, pictures |
| FR-52 | The intro shows every group of parts the simulation has, and is remade when any of them changes | Must | docs/MAINTENANCE.md, release steps |
| FR-53 | In the hangar every named part can be found, lit and pointed at, and has a source; a flight in progress waits unchanged | Must | game/tools/test_hangar.gd |
| FR-54 | Radiators, ducts and rear scoop follow drawings 102-00007 and 102-00008 | Should | tools/models/p51_lines.py, native/tests (radiator hit) |
| FR-55 | With flight help the aircraft stays straight after touchdown: calm, 3 and 5 m/s side wind, crooked, firm | Must | native/tests (landings) |
| FR-56 | Clips have three qualities; the old choice is carried over | Should | game/tools/test_settings.gd |
| FR-57 | Players fly together; each sees the others within 0.6 m in 99% of cases at 30 ms and 1.5 m at 100 ms with 5% loss (equal delay both ways) | Must | native/tests/net_tests.cpp |
| FR-58 | Every accepted hit counts once, and all players see the same damage and kills | Must | native/tests/net_tests.cpp |
| FR-59 | Rubbish, damaged packets, impossible moves and impossible hits do not disturb a game | Must | native/tests/net_tests.cpp |
| FR-60 | A different game version is refused with a clear reason | Must | native/tests/net_tests.cpp |
| FR-61 | No IP address is written to a file or log, or shown | Must | only native/net/udp.hpp handles addresses |
| FR-62 | The same place, time and seed give every player the same air; a replay repeats it exactly | Must | native/tests (weather), game/tools/test_air.gd |
| FR-63 | Gusts are as strong as the scene asks (12%), and rising and sinking air nearly cancel | Should | native/tests (weather) |
| FR-64 | The pilot greys out, blacks out and faints within the published ranges for load and height | Must | native/tests (people) |
| FR-65 | Wounds weaken the limb that is hit; a fainted pilot lets go and gets the stick back when he wakes | Must | native/tests (people), game/tools/test_air.gd |
| FR-66 | The logbook survives updates and damaged files, and stays on the PC | Must | game/tools/test_book.gd |
| FR-67 | An invite code finds only its own flight; a link carries nothing but a code | Must | game/tools/test_book.gd, test_together.gd, tests/join-page.test.mjs |
| FR-68 | The technical document comes before the way into the game on Discord and on the join page | Must | game/tools/test_book.gd, tests/join-page.test.mjs |
| FR-69 | A host never sends a stranger more than the stranger sent | Must | native/tests/net_tests.cpp (forged) |
| FR-70 | The seat has every main part of catalogue figure 102, and the pilot's figure fits it | Should | pictures, tools/models/cockpit.py and pilot.py |
| FR-71 | Others can see that a pilot has fainted | Should | game/tools/test_air.gd |
| FR-72 | The pedal force a pilot can hold follows R&M 2317, table 5.1 | Must | native/tests/tests.cpp (sideslip) |
| FR-73 | A choice of flight help in which the stick moves the surfaces directly | Must | native/tests, hangar and overlay |
| FR-74 | A battle between computer pilots can be watched from any aircraft and any camera, with replay and slow motion | Must | game/tools/test_arena.gd |
| FR-75 | The replay of a battle is the same battle, whoever is followed | Must | game/tools/test_arena.gd (difference 0) |
| FR-76 | The overlay's sums agree with the flight: spare power is what the energy height gains | Must | game/tools/test_arena.gd |
| FR-77 | Clips show every F4 layer and the map | Should | pictures |
| FR-78 | The game can be downloaded from the project's GitHub page; no file above 100 MB | Should | docs/MAINTENANCE.md |
| FR-79 | Full stick at up to 500 km/h does not break a sound aircraft; the wing fails near 89,600 lb in flight too | Must | native/tests (violent, metal) |
| FR-80 | The gyro sight covers a turning target with its dot, up to 100 mils of lead | Must | native/tests (gyro) |
| FR-81 | The gun ports whistle with angle of attack and speed, and not in level flight | Must | native/tests (whistle) |
| FR-82 | What breaks in flight is written in the log with speed and load | Should | flight-log.txt |
| FR-83 | The stick goes no further than an average man can pull, push or move it sideways; force shown in pounds | Must | tests `arm`, `violent`; F7 page 2 |
| FR-84 | The engine heard from outside is compared in numbers with recordings | Should | native/tools/soundpass.cpp |
| FR-85 | A second type flies on the same code without changing the first | Must | native/tools/fingerprint.cpp, test `kurfurst` |
| FR-86 | The player chooses the aircraft; each type has its own model, cockpit, guns, engine and sound, and computer pilots can fly it | Must | tools/test_game.sh, test `kurt` |
| FR-87 | From every cockpit the pilot sees over the nose and through his sight | Must | check in tools/models/bf109_mesh.py |
| FR-88 | A pilot with slow hands can take off in every aircraft by its own handbook method | Must | test `kurt` |
| FR-89 | Streak and flash of a shot start at the muzzle in every view and in clips | Must | tools/test_game.sh (play) |
| FR-90 | Nothing of pilot or wheels comes through the skin of an aircraft | Must | tools/test_game.sh (play), check in tools/models/bf109_mesh.py |
| FR-91 | Pictures, words and instruments on Discord come from the same moment | Must | tools/test_game.sh (play) |
| FR-93 | A clip on Discord is seen to its end, and none lasts less than 7 seconds | Must | tools/test_clips.sh |
| FR-94 | Land is planted before it can be seen, up to 190 m/s at 60 m | Must | game/tools/measure_land.gd |
| FR-95 | Every inside layer works for both aircraft | Must | tools/test_game.sh (play) |
| FR-96 | Each trigger of the K-4 fires its own guns | Must | tools/test_game.sh (play) |
| FR-97 | Both engines start from cold with one key | Must | tools/test_game.sh (play) |
| FR-92 | Nothing on a card stands where Discord lays its small picture | Should | drawn with `cards=` in tools/shoot.sh, looked at |
| NFR-4 | 60 frames a second at 1080p, Medium, on a GTX 970 | Should | Flight log of 0.3.0: mostly 53 to 60, 29 to 38 near the ground. 0.24.0 sends far fewer triangles there; to be measured on his PC |
| NFR-5 | All physics under 1 ms a frame with ten aircraft | Must | measured 0.34 ms on the build machine |
| UP-4 | Old settings files are migrated, newer ones still load, the old file is backed up | Must | game/tools/test_settings.gd |
| UP-5 | Each version runs from its own folder, so going back is running the old one | Must | docs/PLAYER.txt |
