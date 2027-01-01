# Plans and ideas

*30 December 2026. An idea here is no promise. It starts as an experiment and enters a release only through requirements, design and tests.*

## Next
| What | Waiting for |
|---|---|
| Recordings of a real P-51: measure the whistle, then use them for engine and fly-by | Downloads by LandonGam3r |
| Bf 109 K-4 ([10-bf109.md](10-bf109.md)): inside, hangar, cold start, two triggers | Test flights of 0.22.0 |
| Following a round from the belt to the target ([11-ballistics.md](11-ballistics.md)) | Both aircraft as far as they can go |
| Internet multiplayer: relay, encryption, invites that work everywhere, bans | Paused on 1 January 2027; Practice has been tried |
| Rest of the cockpit: floor, side consoles, canopy crank. Seat and K-14 sight are done | Test flights of this version |
| Pilot out of the aircraft: canopy, bailing out, parachute, on foot | The body model proving itself |
| Objectives on the map | Something to do on the ground |
| Leaderboard for all players | Internet multiplayer. Only names and figures that a player chooses to send |

## Idea: 1946 and beyond
A second branch of the project with aircraft that never flew, or never existed: jets that stayed on paper, rockets, and vehicles of our own invention, in scenarios of our own.

- **Rule:** fictional shape, real physics. Each design gets a mass, a structure, an engine and a wing that the simulation accepts. If it cannot fly, it does not fly.
- **How:** an aircraft is already a set of data (`data/`) plus a shape. What must become general first: the engine (now a Merlin with 12 cylinders), the parts list, and the generators of the models.
- **First experiment:** one jet engine model, put into the present airframe as a test bed. Then one fictional aircraft.
- **Care:** our own designs, names and stories. The project does not use names, vehicles or missions from other games.

## Idea: comparing flight models
A tool that puts our P-51D, and later others, next to other data in the same graphs.

| Source to compare with | How | Remarks |
|---|---|---|
| Wartime tests | Typed figures with report and page | Exists in `tools/bench.js`; make it visual |
| Other open flight models | Run them outside our program, compare the results | Check each licence first; their code stays out of ours |
| Commercial simulators | Only by flying them and noting the instruments, or from recordings that they offer themselves | No opening of their files. Publish differences, not judgements |

- **Same test for everybody:** weight, height, power, weather and method are part of each figure. Without them a comparison says nothing.
- **Tests:** top speed at five heights, climb, roll against speed, stall, sustained and instant turn, dive, take-off run.
- **Output:** a graph for each test with the spread of the wartime reports as a band, and a list of what differs and by how much.
- **First experiment:** our own measurements against wartime reports, in one page made by `tools/bench.js`.

## Later
- People on the ground who shoot, take hits and learn, with the same body as the pilot.
- More aircraft of the period. Trees and buildings that can be hit.
- Rain, ice and passing fronts.
- Sound: outside fitted to recordings in 0.21.0; the cockpit has no recording to compare with yet.
- Another engine such as Unreal stays possible: the core does not depend on Godot.

## Sound from simulated flow (Landon's idea, 2027-01-01; waits until the engine is complete)
Not while flying, but once, beforehand: 1. gas in cylinders, ports and exhaust stubs along their length, which gives the true pulse at each engine speed and load; 2. the jet of one stub in three dimensions, offline, with the sound far away calculated from a surface round it; 3. the results fitted into the synthesis as tables. Check: the same comparison with recordings as in 0.21.0 (native/tools/soundpass.cpp). Needs first: port and valve shapes, valve timing, exhaust stub geometry.
