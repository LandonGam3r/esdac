# P-51D rebuild from original documents

## Factory drawings received on 2026-12-27
Microfilm of North American Aviation drawings for the P-51B, 733 frames, supplied by LandonGam3r from a forum. Many sheets are marked for the D too. Only figures are taken from them; the scans stay out of this repository.

| Drawing | Frame | Used for |
|---|---|---|
| 102-00001 General arrangement | HG 470 | Thrust line 1 degree 45 minutes down, fin set 1 degree to one side, areas |
| 102-00005 Main fuselage, 102-00006 forward, 102-00007 scoop | HG 471 to 473 | Outer shape: tools/models/p51_lines.py |
| 102-00009 Front of the cowl and carburettor intake | HG 475 | Nose, intake mouth, crankshaft and thrust line (0.14.0): tools/models/p51_lines.py |
| 102-00008 Radiator air duct and rear of the scoop | HG 474 | Duct frames, places of both radiators, outer shape and exit door of the scoop behind station 159 (0.15.0): tools/models/p51_lines.py |
| 102-10001, -10007, -10023 Wing installation, rear fillet, centre bulkhead | HG 514 to 517 | Not used yet |
| 102-14000 Wing assembly, 102-14001 covered wing | HG 518, 519 | Rib stations, rivets that hold the skin |
| 102-14003 Centre rib, 102-14004 front spar, 102-14005 rear spar | HG 520 to 522 | Web thickness, flanges, depth at the centreline |
| Pilot's seat complete: figures 102 and 103 | Parts catalogue AN 01-60JE-4, p.165 and 166 | Shapes and order used for the seat; sizes by eye |
| About 470 small parts, and 100 of engine mount, coolant, fuel cells and cockpit floor | HG 1 to 469 | Not used yet |

**Still missing:** the skin drawings (102-14030, -14034, -14035, -14038, -14701) for sheet thickness, the fuselage assemblies (102-31...) for frames and longerons, tail surfaces (102-2...), and anything drawn for the D alone (canopy, rear deck, 106- and 109- numbers). The set stops at 102-14005, so a later reel should hold them.

**Measurements used:** R&M 2359 (ailerons on a model Mustang wing: lift per radian of aileron 0.70, half of it lost between Mach 0.71 and 0.78) and NACA's flight tests of new ailerons on the XP-51 (roll helix 0.08 at 17 degrees). **R&M 2317, figure 12** (P-51D with a 9% larger fin, 46 inHg, 2700 rpm): 0.65 degrees of rudder for a degree of sideslip at 140 mph, about 0.9 at 330. Ours, with the standard fin: 0.67 at 148, 0.76 at 243, 0.82 at 335 (since 0.10.0). **Manual p.104 to 113 and 130:** travel of aileron 10, 12 or 15, elevator 30 up and 20 down, rudder 30, tail wheel 6 degrees. **To compare next:** pedal force (about 5 lb for a degree at 150 mph, 22 at 300, 38 at 400). **Still estimates:** moments of inertia, stick forces, speed of the pilot's hand, tyres.

**Used since 0.20.0:** parts catalogue figure 98 (K-14 sight); the pilot's manual of the P-47N, 1945, for the use and the scales of the K-14; NACA TM 948 (Schrenk) for the spread of the lift; NACA TM 1397: designed for 12 g at 8,000 lb, failed at 89,600 lb. The source of the whistle: pilots and owners on forums (Maurice Hammond blew compressed air over the muzzles and got the same sound). No measurement found.

**Used since 0.19.0:** R&M 2317, table 5.1 (Mustang III): pedal force for a degree of sideslip, with power 7 to 9.5 lb between 250 and 450 mph, gliding 8.5 to 24.5 lb. The limit of the leg is taken as 180 lb. **To compare, not used:** NACA's tests of the P-51H (rudder 25 and 30 degrees either side, ailerons 15, elevator forces above 8 lb for each g over 250 mph), and the stretch of its control system under load, which we do not simulate: about 2.5 degrees of aileron for 20 lb on the stick. **Still estimates:** what an arm can hold on ailerons and elevator.

**Used since 0.13.0:** manual p.160 and 162 (engine mount), p.107 to 114 (control cables), and the parts catalogue AN 01-60JE-4 of 1952 to 1954, figures 9 and 10 (mount parts, fuselage frame stations 80.75 to 248).

**Known gap:** our fin is set at 0.35 degrees (tuned for the simple slipstream model); the drawing says 1 degree.

---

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

## Tail (0.12.0)
- **Parts catalogue AN 01-60JE-4, figure 6 and page 25:** ribs of the tailplane at 3 15/32, 15, 24 3/4, 35 1/4, 46 3/4, 59, 62 7/8 and 70 1/2 inches; of the fin at 10 and 19 (canted), 29 1/2, 40, 50 1/2, 54 9/16 and 61 1/2.
- **Manual pages 85 to 88:** fin with front and rear spar, flanged ribs and stringers; fabric on elevators and rudder; elevator hinges at the outer end, the middle and the horn; three rudder hinges.
- **NACA TN 1719** (F-51D, reinforced tail, 13.18 ft span and 41 sq ft like ours): the standard tailplane yields at 5,570 lb; 8,500 lb is above its failing load; buffeting adds up to 2,500 lb, 0.376 times pressure and area.
- **Estimates:** place of the spars in the chord, ribs of elevators and rudder, thickness and share of each part, hinge and fabric strength, height reference of the fin stations. The fin's strength is chosen so that a sound one survives a spin at 200 mph.

**Used since 0.29.0:** manual p.109 (pedestal with trim controls), p.327 (throttle box), p.364 (front switch panel and its wiring), p.112 (rudder pedals). Radio, oxygen regulator, canopy crank, floor and hand pump have no figure with sizes: shapes by eye (e).
