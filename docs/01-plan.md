# Phase 1: Plan and feasibility

**Goal.** Test to the extreme what is possible in three fields, with Claude building and LandonGam3r directing and test-flying: game code with 1:1 physics, combat and engineering; a Discord presence fed live from the simulation; computer players that teach themselves. A flight combat simulator is the first subject; the project is not bound to a period. What works also serves the IL-2 Discord Presence project. Success for this stage: one aircraft whose performance matches wartime tests and which is enjoyable to fly.

| Milestone | Done when | State |
|---|---|---|
| 0 Scope and design | These documents, versioned saves, update plan | Done |
| 1 Flight core | P-51D matches published speed, climb, stall and turn | Done, see PERFORMANCE.md |
| 2 First flight | Flyable in the browser with simple graphics | Done |
| 3 Guns and damage | Losing part of a wing really changes the lift | Done, native/tests |
| 4 Dogfight | An AI opponent obeys the same physics | Done, native/tests |
| 5 Native version | Godot, cockpit, terrain, joystick | Built as 0.2.0; waiting for the first run on LandonGam3r's PC |
| 6 Release | Missions, installer, updates, maintenance | |

**Out of scope until milestone 4 works:** a second aircraft, multiplayer, campaigns, VR.

**Constraints.** Target PC: GTX 970, i5-4690K. No files or data taken from IL-2, DCS or War Thunder. Claude cannot feel the aircraft fly, so LandonGam3r's test flights decide handling.

**Main risks.** Handling feel (countered with flight logs and quick rounds), scope growth (countered by the rule above), art quality (solved so far with our own generated model), the move to Godot (countered by keeping the physics free of any engine).

**Link with the IL-2 robot player.** The robot plan needs a fast simulator that runs without graphics so a pilot can practise many fights. This core does that. The same pilot code can serve milestone 4 here; IL-2's own flight model differs, so anything learned here would need adapting.
