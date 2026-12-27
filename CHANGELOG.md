# Changelog

## 0.3.0 (2026-12-27)
- The P-51D is rebuilt from the maintenance manual AN 01-60JE-2 (1945): outline, stations, wing, tail, wheels, canopy. The old shape was up to 9 inches off.
- Wing, tail and wheel dimensions in the flight model come from the manual too. The centre of gravity and the line of thrust sit at their own heights.
- 62 internal parts with places, materials and sources (data/p51d_parts.js). Bullets pass through them in order and lose energy in each.
- Fuel tanks seal themselves until shot to pieces. Control cables, guns, ammunition, armour, longerons, hydraulics, gunsight, instruments and oxygen can each fail.
- F4 shows the inside of your aircraft and what is damaged.
- Gun positions and the sight line follow the bore-sighting diagram.
- High and Ultra: removed a shading effect that made dark smears. Trees and clouds are cut back when a lower resolution is not enough.

## 0.2.1 (2026-12-27)
- Fixed: the fuselage and pilot were inside out, so you could look through the aircraft. Every build is now checked for this.
- Fixed: rudder pedals also moved roll and pitch. Each control now follows exactly one axis.
- New: joysticks are read directly from Windows, so sliders and every other axis appear by name. Stick, pedals and throttle are recognised by themselves.
- New controls page with live bars for every axis. Connected devices are written to the flight log.
- Changed settings: joystick axes and buttons are recognised again once; dead zone and softness are kept.

## 0.2.0 (2026-12-26)
- New native Windows version in Godot 4.8 with the flight physics moved to C++.
- Guns, ballistics, damage by section, leaks, fire and structural failure.
- AI pilots flying the same physics, in four skill levels, with friends and up to six enemies.
- 41 km of land with fields, hedges, woods, villages, rivers, sea, an airfield and volumetric clouds.
- P-51D with working cockpit, moving parts, breakable sections and bullet holes.
- Any joystick, several devices at once. Settings, flight log and automatic resolution.
- The browser version stays in the project as the physics reference.

## 0.1.0 (2026-12-25)
- P-51D flight model with 21 automated flight tests against published figures.
- Playable browser version: island, airfield, cockpit, chase and fly-by views, sound.
- Keyboard, mouse, touch and joystick control, optional flight help, autopilot.
- Flight log for test-pilot feedback. Versioned settings with migrations.
