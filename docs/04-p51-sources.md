# P-51D rebuild from original documents (proposal for 0.3)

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
