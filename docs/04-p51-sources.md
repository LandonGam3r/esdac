# P-51D rebuild from original documents

**State in 0.4.0:** step 3 is done as our own model of engine, pipes and frame ([05-inside.md](05-inside.md)); its sizes wait for the factory drawings. **State in 0.3.0:** steps 1, 3 and 4 are done; step 2 is done from the manual's drawings (about half an inch reading error), not yet from the factory tables; step 5 is next. In 0.2.1 the belly and tail were up to 9.2 in off, the wing 8.8 in too high, the canopy about 5 in too tall, the width right within 1 in.

**The manual** (519 pages, LandonGam3r's copy, revised after 2 February 1945) is a source and is not stored in this repository. Pages below are pages of that scan: 17 to 21 dimensions, stations, tanks; 88 wing; 107 to 113 controls; 116 fuselage; 162 engine; 233 to 240 fuel; 246 oil; 253 cooling; 404 and 409 armour and guns; 410 bore sighting.

**Estimates that matter:** height of the centre of gravity (14 in below the reference line, from the main weights), what a .50 round goes through (22 mm of steel close in), strength of each part, and depth and height of parts read by eye from drawings.

## Why
In 0.2.1 the fuselage is 15 cross-sections estimated by eye, and hits inside it are five capsules plus chance (combat.hpp, `strike`).

## Sources
| Need | Source | Access |
|---|---|---|
| Wing shape, P-51D | NAA drawing 106-00006, Ordinates | AirCorps Library, membership |
| Fuselage and cowl shape | NAA 102-00005, 102-00006 (B/C main and forward) | Same; not yet confirmed there |
| Scoop, radiator and oil ducts, carburettor intake | NAA 102-00007, -00008, -00009 | Same |
| Rear fuselage top and canopy, D | Few original points survive; reconstruct and check against photographs | - |
| Systems, tanks, armour, stations, control travel | AN 01-60JE-2 Erection and Maintenance | Scan on ww2aircraft.net, thread 50132 |
| Frames, spars, skin thickness | AN 01-60-3 Structural Repair | AirCorps Library |

## Rules
- No files, meshes or textures from other games, and nothing traced from them.
- Wartime US government manuals first. Library drawings: their terms limit use to internal purposes and forbid passing library material on. Ask before using them here.
- The Aviation CAD TechNotes package is for personal, non-commercial use only: comparison only, never shipped.
- Every number in data files gets a source: drawing or manual page, or "estimate".

## Steps
1. Read the manual; replace estimates in data/p51d.js and record page numbers.
2. Outer shape from the tables; a test reports the largest deviation in millimetres.
3. Inside: spars, frames, engine, tanks, radiators, lines, cables, guns, armour, pilot as real shapes.
4. Bullets pass through those shapes and lose energy in each; no dice for what was hit.
5. Blender: fine detail baked to textures, torn-metal versions of each section. Scripts in the repo, so it can be repeated.
6. Medium quality on a GTX 970 stays at 60 frames a second.

## Where dimensions can still come from (looked up 2026-12-27)
| Source | What | Cost |
|---|---|---|
| Structural Repair manual AN 01-60-3 (Aug 1944), AirCorps Library | Skins, spars, rivets, repairs: 532 pages | One PDF, sold separately |
| Aviation CAD Technotes | Points and dimensions read from the factory drawings | One-off; check the licence: personal, non-commercial |
| Online Aviation Library | 490 drawings redrawn in CAD | One-off |
| Smithsonian archives | Microfilm of the original drawings | Research request |
| Internet Archive | Wartime pilot and flight manuals | Free |

Other games: compare behaviour and look, never files, meshes, textures or tables taken from them.
