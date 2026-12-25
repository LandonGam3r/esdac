# Phase 2: Requirements (milestones 0 to 2)

| Id | Requirement | Priority | Checked by |
|---|---|---|---|
| FR-1 | Speed within 3%, climb within 10%, stall within 5% of published figures | Must | tests/core.test.js |
| FR-2 | Take off, fly, stall and land under one set of physics | Must | tests/assist.test.js |
| FR-3 | Keyboard, mouse, touch and joystick control | Must | browser test; joystick by Landon |
| FR-4 | Flight help that can be switched off | Must | tests/assist.test.js |
| FR-5 | Cockpit, chase and fly-by views | Should | browser test |
| FR-6 | Flight log that can be copied and sent to Claude | Must | browser test |
| NFR-1 | 60 frames a second at 1080p on a GTX 970 | Should | Landon, not yet measured |
| NFR-2 | Physics always run at 240 steps a second, whatever the frame rate | Must | app/main.js |
| NFR-3 | No accounts, no data leaves the computer | Must | no network calls except the web font |
| UP-1 | Settings from every older version keep working | Must | tests/app.test.js |
| UP-2 | Works without any third-party library | Must | index.html |
| UP-3 | Current Chrome, Edge and Firefox with WebGL 2 | Must | MAINTENANCE.md |
