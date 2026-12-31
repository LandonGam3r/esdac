# E.S.D.A.C. AI Research Application

![Intro](media/intro.gif)

**Extreme (combat, physics and engineering) Simulation, Discord rich presence Advanced Capabilities and AI ingame computer controlled learning research Application.**

A test of how far three things can go: game code written by Claude with physics at 1:1, a Discord presence that reports live from inside the simulation, and computer pilots that teach themselves. The first subject is a P-51D, simulated from the inside out: from the gas in the cylinders, through crankshaft and propeller, into the spars and rivets. What works here also feeds the IL-2 Discord Presence app.

**[Download the game for Windows](https://github.com/LandonGam3r/esdac/archive/refs/heads/download.zip)** (about 115 MB). Unzip it and run ESDAC.exe. It is not digitally signed, so read the [technical document](docs/TECHNICAL.md#8-security-and-privacy) first; it also says how to check your copy.

- **Engine:** gas pressure and temperature in 12 cylinders by crank angle, shown at its real speed or up to 1000 times slower.
- **Circuits:** coolant, oil, fuel, hydraulics and oxygen with pumps, valves and leaks.
- **Weather:** wind, gusts, thermals and hills as one formula that all players share; a map with layers.
- **The pilot:** heart, blood, oxygen, wounds and consciousness, compared with published figures.
- **Multiplayer (first version, home network):** hosted by a player or by a small server without graphics. No accounts, and no IP address is logged or stored.
- **Hangar:** cut the aircraft open, take it apart, run its engine in slow motion and click any of 993 parts for its name and source.
- **Structure:** stress in 1,159 elements, the tail included; parts fail one by one.
- **Damage:** every bullet goes through skin and parts.
- **Pilots:** a squadron with names and records that learns by fighting itself, inside the game.
- **AI battle:** watch the pilots fight each other from any aircraft or a free camera, and see their thoughts and the sums behind the flight.
- **Replay:** the same flight again through the same physics.

Everything here is our own work, based on wartime documents and factory drawings, which are read for their figures and not included. Nothing comes from other games. Built with Claude; directed and test-flown by LandonGam3r.

| Folder | What |
|---|---|
| `native/core` | Physics, damage, pilots, learning (C++17, no engine code) |
| `native/gd` | Link to Godot 4.8, joysticks, Discord |
| `game` | The game |
| `core`, `app` | The first browser version, kept as a reference |
| `data`, `tools` | Aircraft data, model generators, tests, release script |
| `media` | Intro, logo of every version and the Discord pictures |
| `docs` | Plan, requirements, design, sources, maintenance |

**Start here: [technical document](docs/TECHNICAL.md).** [Security check](docs/SECURITY.md). [Plans](docs/09-roadmap.md).

Building and testing: [docs/MAINTENANCE.md](docs/MAINTENANCE.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Not affiliated
This is a free, non-commercial research project. It is not made, approved or supported by The Boeing Company, North American Aviation's successors, Rolls-Royce, Discord, or the makers of any other flight simulator. "P-51" and "Mustang" are used only to say which historical aircraft is simulated; names and trademarks belong to their owners. The code licence below covers this project's own work and gives no rights to those names. Rights holders with a question can open an issue.

## Licence
GNU General Public License, version 3: see [LICENSE](LICENSE). Copyright (C) 2026 LandonGam3r. You may use, change and share this; a changed version that you share must come with its source under the same licence. Parts by others keep their own licences: [docs/LICENCES.txt](docs/LICENCES.txt).
