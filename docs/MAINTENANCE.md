# Phase 7: Maintenance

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
| Godot (from milestone 5) | Not used yet | Pin one version; upgrade as its own mini-project |

**Signals that something is wrong:** the "simulation broke" screen, a failed flight test, or frame time in the copied flight log above 17 ms.

**Rhythm:** before each release, plus a check twice a year.
