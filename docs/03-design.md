# Phase 3: Design

```
data/p51d.js ──► core/flightmodel.js ◄── core/pilot.js (autopilot, later the AI)
                      ▲       │
app/assist.js ◄ app/input.js  ▼
                 app/main.js ──► render.js, gauges.js, audio.js
```

- **core/** is pure physics: no drawing, clock or browser code. It runs the same in Node, a browser or, later, behind Godot.
- **data/** holds numbers only, with a `schema` version. Each block says whether it is from a report, estimated or tuned.
- **app/** is the browser game. The adapters around browser features are input.js, render.js, audio.js and settings.js.

**How the physics work.** The wings are 14 sections, the tailplane 4 and the fin 2. Each has its own airspeed, angle, lift, drag and stall. Propeller wash, torque, gyroscopic effect, compressibility and ground effect are included. `section.health` scales a section's force and is the hook for milestone 3.

**Hangar (0.15.0).** `game/scripts/hangar.gd` has its own viewport, world and `FlightSim`, so nothing leaks into a flight. Names come from UV.x of the inside meshes: element, circuit or cable numbers, and for plain metal an index into `names` of inside_rig.json, written by `tag()` in tools/models/p51_inside.py. A new part needs a `tag()`, a place in `GROUPS` and one in `APART`.

**Damage (0.3.0).** data/p51d_parts.js -> tools/gen_parts.js -> p51d_parts.hpp (hits) and p51_parts.json (cutaway). `World::strike` follows the bullet through skin and parts; `injure` turns a hit part into an effect on the flight, engine, guns or pilot. Only one thing is chance: whether an incendiary starts a fire. The part list belongs to the P-51D; a second type needs `Damage::part` to take its size from the aircraft data.

**Inside (0.4.0).** Each aircraft owns a `Plant` (fluids and 12 cylinders) and an `Airframe` (stress). `Aircraft::systems` and `structure` step them; `gauges()` copies the results to the older `Damage` fields, which AI and messages read. Element numbers are shared by airframe.hpp, p51_inside.py and hud.gd; circuit numbers by p51_inside.py and inside.gd. Change them together.

**Known simplifications.** The browser version keeps its old drawn shape.  Spins are not validated. Roll rate was tuned by judgement, because no readable figure from the NACA roll charts was found. There is no engine overheating, wind or turbulence. Trees and buildings do not collide. The body shape is a stand-in.

**Replay (0.5.0).** sim.cpp stores a snapshot of the whole world every few seconds and the controls of every step. Going to a moment loads the snapshot before it and flies on with the same controls, so nothing in the engine or structure is approximated. Consequences: the physics must stay deterministic (no clock, no unseeded chance), and a replay is only valid in the version that made it, so replays are not saved to disk. Every object the world points to must be re-pointed in `Aircraft::copy`.

**Looking ahead (0.5.0).** `predict()` copies the world and flies the copy on another thread with the controls held. The presence sends the state of 7.5 seconds later, the middle of the 15 seconds that Discord shows it.

**Keys (0.5.0).** `Controls.ACTIONS` is the only list of keys: the menu, the F1 panel and the input all read it. Settings hold only what the player changed.

**Real speed (0.6.0).** moving.gdshader draws each moving engine part at up to 12 moments of one picture, and each pixel picks one of those moments: true shutter blur without sorting or extra passes. disc.gdshader computes the same for the propeller. Both follow from the angle turned in that picture, so slow motion needs no special case.

**Squadron (0.6.0).** native/core/squadron.hpp trains on its own low-priority threads and shares nothing with the running flight: a flight gets a copy of a pilot (`set_flyer`), so later learning cannot change a flight or its replay. The file is user://squadron.txt, written to a second file first. docs/06-learning.md explains the learning.

**Shape and structure from drawings (0.7.0).** tools/models/p51_lines.py holds the factory tables as typed figures; p51_shape.py makes smooth sections from them (square of the half width against height, so that top and bottom close round) and keeps the manual outline where the D differs. The bay layout is written in four places that must agree: airframe.hpp (`rib`), p51_inside.py (`RIB`), skin.gdshader (`RIB`) and hud.gd (counts).

**Graphics driver (0.6.0).** See adr/005.

# Native version (0.2.0)

```
data/p51d.js ─► tools/gen_data.js ─► native/core/p51d_data.hpp
native/core (C++17, no engine code): aircraft, assist, combat, ai, synth, fields
        ▼
native/gd/sim.cpp  FlightSim: the only file that knows both sides (axes and types)
        ▼
game/scripts: main ─ world, scenery, aircraft, effects, sound, hud, menu, controls, settings
```

- **native/core** is now the master for flight; the browser version stays as the reference it is compared with.
- **Models, land and textures are generated** by tools/models and tools/world. Change the script and rebuild; never edit the result.
- **Map samples sit at texel centres.** Height and cover are 20 m apart, roads and rivers 10 m. Shaders must add the half step or the drawn land slides away from the physical land (found and fixed in 0.2.0).
- **Hedges and fields** use the same hash in fields.hpp and fields.gdshaderinc. Change both together.
- **Floating origin:** the simulation uses 64-bit positions; `GameWorld.origin` keeps what is drawn close to zero.
- **Settings** have a schema number and ordered migrations in settings.gd.

**Damage (0.3.0).** data/p51d_parts.js -> tools/gen_parts.js -> p51d_parts.hpp (hits) and p51_parts.json (cutaway). `World::strike` follows the bullet through skin and parts; `injure` turns a hit part into an effect on the flight, engine, guns or pilot. Only one thing is chance: whether an incendiary starts a fire. The part list belongs to the P-51D; a second type needs `Damage::part` to take its size from the aircraft data.

**Known simplifications.** The browser version keeps its old drawn shape.  Trees, buildings and parked aircraft cannot be hit. Spins are not validated. AI is tuned by judgement. Every aircraft is a P-51D. The AI has no blackout.
