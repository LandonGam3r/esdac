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

**Known simplifications.** The browser version keeps its old drawn shape.  Trees, buildings and parked aircraft cannot be hit. Spins are not validated. AI is tuned by judgement. Every aircraft is a P-51D.

**Weather (0.17.0).** `native/core/weather.hpp`: `Sky` is a pure function of place, height, time and `Params`. `World::setSky` keeps older skies alive, because snapshots and bullets still point at them. Time is `World::time + skyAhead`; in multiplayer `skyAhead` makes it the host's time. The host sends `Params` once, in Welcome. Clouds, map and aircraft ask the same `Sky`.

**Airflow (0.17.0).** `native/core/flow.hpp`: one horseshoe vortex for each section with the lift of this moment, plus the propeller stream. Only for looking at. `FlightSim.airflow` returns finished ribbons, turned to the camera.

**Pilot's body (0.17.0).** `native/core/human.hpp` knows no aircraft: `step(dt, Env)` takes load, pressure, oxygen, effort and smoke. `Aircraft::seat` feeds it 60 times a second and takes back `grip` (hands, left leg, right leg) and `awake`. `Damage::pilot` is his health, for older code. In multiplayer the body runs only on its owner's PC (`bodily`); others receive grip, awake and health in `Cond`.

**Logbook (0.17.0).** `game/scripts/logbook.gd`, user://logbook.json with its own schema. A flight counts after 10 seconds in the air.

**Invites (0.17.0).** `game/scripts/invite.gd`. Code: 8 of 31 letters from the system's random source. On the home network the host answers only to its own code. A second copy of the game hands the code to the first through user://join.txt.

**Pilot and seat (0.18.0).** `tools/models/pilot.py` describes the body as signed distances, joined smoothly, and turns them into triangles with marching cubes (scikit-image). `cockpit.py` makes the seat as its own part, so that every aircraft shows it, inside and outside. `AircraftModel.watch` turns the head.

**AI battle (0.19.0).** Mode "arena" in main.gd, panel, director and free camera in arena.gd. `main.own` is the aircraft that is looked at; it is 0, the player, in every other mode. All aircraft run in full detail there, so that following another one changes nothing in the simulation and the replay stays exact. The pilots are copies of the squadron as it was at the start; training goes on beside it.

**Data overlay (0.19.0).** dataview.gd draws, `FlightSim.physics(id)` and `FlightSim.mind(id)` deliver. Drag is not taken from a formula: it is the force along the flight path that remains after pull and exhaust. `AiPilot::Mind` is written while the pilot decides, and never read by him.

**Clips of layers 4 and 5 and of the map (0.19.0).** A clip is drawn 10 seconds late, so the moment has to be kept: `Flow::save` keeps the vortices as plain numbers (`air_state`), and the lines are worked out later for the camera of the clip (`air_lines`). The map keeps its place, track and aircraft.

**Flight help (0.19.0).** `Assist::follow` (full) turns the stick into a wanted turn; `Assist::light` passes it on. `Aircraft::hold` says what share of the travel the pilot can hold at this speed; for the rudder it follows from R&M 2317, table 5.1, with a push of 180 lb.

**Two data files (0.19.0).** boot.gd runs before everything else and loads ESDAC-land.pck (heights, cover, lines). Without it the game says so and stops.

**Muscles and load (0.20.0).** `Aircraft::step` moves a surface at a speed that falls with the force (Hill's curve, a / F0 = 0.25); letting go is quick. `structure()` gives the wing half of the strips' own lift and half of an ellipse (Schrenk), because the strips know nothing of the flow round the tip. `Airframe::spread` has the same shape, so that bench and flight agree.

**Gyro sight (0.20.0).** sight.hpp: the dot goes to turning rate times time of flight, with a delay of one time of flight (estimate). It only draws and never steers, so replays need not store it.

**Whistle (0.20.0).** synth.hpp: six tubes, loudness from angle of attack and speed. Since 0.21.0 the pitches are measured: 1,000 to 1,080 Hz and a weaker tone near 1,465 Hz in a pass at 91 m/s.

**Strength of the arm (0.21.0).** `Aircraft::stickLimit` balances the pilot's pull (Gough and Beard, NACA 1936: 91 lb, 76 push, 35 sideways) against the force of the air: `lbAileron` and `lbElevator` are pounds for full travel at 10 kPa. In a pull-up the air lifts the elevator along with the hand (`floats`), which is why a few pounds more give another g. The flight help, the autopilot and the computer pilots give their commands as effort; `strain()` turns that into travel.

**Voice of the engine (0.21.0).** `Voice` in synth.hpp holds sixteen numbers, found by a search that compared three simulated passes with three recordings (Freesound 143561, 437785, 437787) in octave bands and in the share of pure tones in each octave. `native/tools/soundpass.cpp` renders a pass for such a comparison. The recordings are measured only; no part of them is in the program.

**More than one type (0.21.0).** `AircraftData` comes from data/<type>.js by tools/gen_data.js. `TypeData` holds what differs in kind; its defaults are the P-51. Run `native/tools/fingerprint.cpp` before and after a change that should not touch the P-51: the number must stay the same. Since stage 3 of the Bf 109 structure (`Airframe::type`), parts (`partsOf`), guns (`gunKind`) and engine systems (`Db605`) also exist for a second type. Still for the P-51 alone: model and cockpit in the game, computer pilots, sound.

## Aircraft types in the game (0.22.0)
`FlightSim.add_plane_of(team, kind)` puts data of type `kind` into the world (0 P-51D, 1 Bf 109 K-4); `AircraftModel.kind` chooses model, pose, gauges, paint and parts list. Places that differ are asked from the model: `eye()`, `centre()`, `engine_at()`, `name_of()`. `World::aimGun()` and `sightUp()` tell the computer pilot which gun he aims with and where his sight sits. Every branch leaves the path of type 0 untouched; the fingerprint proves it. A third type adds a data file, a parts file, a mesh script and one entry in `AircraftModel.NAMES`.

## Trees by distance (0.24.0)
`Scenery.BAND` holds the limits of five forms of a tree: 508, 248, 46, 56 and 15 triangles. Each form is a layer with its own size of square. A square is shown only when its band can lie in it, seen from the eye in three dimensions; the shader then hides the single trees outside the band. Hiding in the shader alone still costs every triangle. `seq=... count=1` prints the triangles of a picture. `set_detail(k)` scales these limits with the quality and with `relief`. Clouds: the march starts at 16 depths in a 4 x 4 pattern and `air.gdshader` gives each of the 16 the same weight, so the pattern cancels.
