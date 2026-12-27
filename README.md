# Load Path

![Logo](media/logo.png)

A WW2 combat flight simulator that works from the inside out. The name is an engineering term: the way a force travels through a structure. Here it runs from the gas in the cylinders, through crankshaft and propeller, into the spars and rivets of a P-51D.

- **Engine:** gas pressure and temperature in 12 cylinders by crank angle, shown at its real speed or up to 1000 times slower.
- **Circuits:** coolant, oil, fuel, hydraulics and oxygen with pumps, valves and leaks.
- **Structure:** stress in 540 elements; parts fail one by one.
- **Damage:** every bullet goes through skin and parts.
- **Pilots:** a squadron with names and records that learns by fighting itself, inside the game.
- **Replay:** the same flight again through the same physics.

Everything here is our own work, based on wartime documents. Nothing comes from other games. Built with Claude; directed and test-flown by LandonGam3r.

| Folder | What |
|---|---|
| `native/core` | Physics, damage, pilots, learning (C++17, no engine code) |
| `native/gd` | Link to Godot 4.8, joysticks, Discord |
| `game` | The game |
| `core`, `app` | The first browser version, kept as a reference |
| `data`, `tools` | Aircraft data, model generators, tests, release script |
| `media` | Logo of every version and the Discord pictures |
| `docs` | Plan, requirements, design, sources, maintenance |

Building and testing: [docs/MAINTENANCE.md](docs/MAINTENANCE.md). Changes: [CHANGELOG.md](CHANGELOG.md).
