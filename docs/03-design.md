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

**Known simplifications.** Spins are not validated. Roll rate was tuned by judgement, because no readable figure from the NACA roll charts was found. There is no engine overheating, wind or turbulence. Trees and buildings do not collide. The body shape is a stand-in.
