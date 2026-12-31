# E.S.D.A.C. technical document

*Version 0.19.0, 31 December 2026. Read this before you install the program or join a flight.*

**In one minute**

- E.S.D.A.C. AI Research Application is a free, open-source combat flight simulator for Windows. It is a research project, not a finished game.
- It simulates one aircraft, the North American P-51D, from the inside out: gas in the cylinders, fluids in the pipes, stress in the structure, air over each part of the wing, and the body of the pilot.
- The code is written by Claude, an AI model made by Anthropic. LandonGam3r directs the project and test-flies it.
- It needs no account, shows no advertising and collects no data about you.
- It is not digitally signed, so Windows will warn you the first time. [Security](#8-security-and-privacy) says how to check your copy.
- Multiplayer works on a home network. Its traffic is not encrypted yet.

## 1. Goals

| Goal | What it means here |
|---|---|
| Find out how far game code by an AI can go | Everything is made with Claude: physics, graphics, tools, tests and these documents. No code, data, models or sounds from other games |
| Physics at 1:1 | A result should follow from a cause. The aircraft is not told that it stalls; the air lets go of one part of the wing |
| Pilots that teach themselves | Computer pilots get better by fighting each other on your own PC |
| Live reporting | Discord shows what happens inside the simulation at this moment |
| Open to check | Source, tests, measurements and known faults are public |

**What it can be used for:** flying and fighting for fun; seeing how an engine, a wing or a fuel system works; trying "what if" with real numbers; studying learning pilots or network prediction; as a base for other vehicles.

**What it is not for:** learning to fly a real aircraft, engineering decisions about real aircraft, or medical questions. The models are simplified and tuned on a limited number of wartime figures.

## 2. How it is built

```
wartime reports, manuals, factory drawings (figures only)
        |
data/*.js  -->  native/core   C++17, no libraries, knows nothing about graphics or Windows
                    |
        +-----------+-------------+
        |                         |
native/gd  (bridge to Godot)   native/tools/server.cpp  (dedicated host, no graphics)
        |
game/  Godot 4.8: picture, sound, menus, controls, Discord
```

- **The core stands alone.** It can run in tests, in the server, or behind another engine.
- **Fixed steps:** 240 a second, whatever the frame rate. The same start and the same stick movements give exactly the same flight. Replays use this: they store the controls and calculate the flight again.
- **Generated models:** the shape, the inside, the land and the textures come from scripts in `tools/`.

## 3. The aircraft

**Air.** Wing, tailplane and fin are divided into sections. Each has its own airspeed, angle, lift, drag and stall. The calculation covers the propeller stream, torque, gyroscopic effect, compressibility near the speed of sound, ground effect, flaps and damage. The F4 layer *Airflow* draws the air around the aircraft from the lift of these sections (lifting-line theory). It leaves out the fuselage and the thickness of the wing.

**Engine.** The Packard Merlin V-1650-7 has 12 cylinders with their own gas pressure and temperature at every crank angle, two-speed two-stage supercharger, aftercooler, carburettor, ignition, starter and propeller governor.

**Circuits.** Coolant, oil, fuel, hydraulics, oxygen and electricity flow through pumps, valves, tanks, breakers and bullet holes.

**Structure.** 1,159 elements carry the loads: spars, stringers, frames, skin with rivets, tail, engine mount and landing gear. They fail one by one, and the aircraft bends, loses parts or breaks.

**Guns and damage.** Each .50 bullet has its own flight, with drag, drop and wind. On impact it follows a straight line through skin and parts, loses energy in each and damages what it meets.

**How it is checked.** Speed, climb, roll, stall, turn, take-off and engine power are compared with wartime reports; the list of sources is in [04-p51-sources.md](04-p51-sources.md). Where a figure is an estimate, the data file says so.

## 4. The weather

Weather is one formula of place, height, time and a starting number. Every PC that knows the starting number has exactly the same air without sending it.

- **Wind** grows with height, turns with height and slows near the ground.
- **Gusts** come in five sizes from 25 to 900 metres. The larger ones are stronger, as in measured air. A gust under one wing rolls the aircraft.
- **Thermals** rise in columns with sinking air around them, drift with the wind and fade after a while.
- **Hills** push the wind up on one side and down on the other.
- **Clouds** move with the wind of their own height.

There are four scenes: calm morning, summer afternoon, fresh wind and rough front. The map (F6) shows land, wind at a chosen height, rising air and clouds.

*Not there yet:* rain, ice, lightning, fronts that pass, wind shadows behind buildings.

## 5. The pilot's body

`native/core/human.hpp` is a model of one person. It knows nothing about aircraft, so it can later be used for people on foot.

| Part | What it does | Compared with |
|---|---|---|
| Heart and blood pressure | Pressure at the eyes falls by 22 mmHg for each g. Reflexes raise the pulse, but need seconds | FAA, *Sustained Acceleration Exposure* |
| Sight | Colour goes, then the edges, then everything at about 20 mmHg | The pressure inside the eye |
| Consciousness | The brain has oxygen for about 5 seconds. After fainting it takes about 11 seconds to wake, and longer to think clearly | FAA, same |
| Anti-g suit | Helps by about 1.2 g | US Army Air Forces Technical Report 5433 (1.1 to 1.7 g) |
| Oxygen | The lungs take what the air at that height offers, with or without the mask. Without oxygen he can work for about 2 minutes at 25,000 ft and less than 1 at 35,000 | FAA, *Hypoxia* (3 to 5 minutes, and 30 to 60 seconds) |
| Wounds | Seven body parts with their own depth and bleeding. A shot arm is weaker on the stick, a shot leg on the rudder | Judgement, not measured |
| Blood | 5.2 litres. Losing 40% gives a racing heart and little strength; losing half kills | General medical classes of blood loss |
| Tiredness | Arms tire when they pull hard, and recover | Simplified muscle model |

Computer pilots have the same body. The values are for one average, trained man. Real people differ a lot. This is a game model and no medical information.

*Not there yet:* cold, decompression sickness, treatment by others, leaving the aircraft.

## 6. The learning pilots

A squadron of 24 pilots has names, records and characters. Each has a small brain of adjustable numbers. A pilot tries a small change, flies the same fights as before and keeps the change only if it clearly helped. The weakest retires now and then.

- This runs on your own processor, at low priority, in the background. You can turn it off.
- It uses no language model and no service on the internet. Nothing you do is sent anywhere to train anything.
- Pilots see what a person could see, and use the same controls and the same aircraft as you.

Details: [06-learning.md](06-learning.md).

## 7. Multiplayer

**The idea.** Your own aircraft is always calculated on your own PC, so your controls never wait for the line. Between two updates every PC flies the others with the full flight model. A host checks that everybody plays by the rules.

- **Hits:** what the shooter saw counts. The host checks whether the shot was possible, and the target's PC works out the damage.
- **Accuracy in our tests:** with 100 ms delay each way and 5% of the packets lost, others are shown within 0.4 metres of their true place 99% of the time.
- **Known weakness:** if a line is much slower in one direction, the error can be metres. No program can measure that from the ends.

**Player host or dedicated server**

| | A player hosts | `esdac-server.exe` |
|---|---|---|
| Rules, damage, weather | The same code | The same code |
| Players now | Up to 8 | Up to 32 |
| When the host leaves | The flight ends | It goes on |
| Fairness | You have to trust the host | Nobody who plays is the host |
| Extra computer | None | One, without a graphics card |

**What the server needs.** Measured with real clients on one PC (2.3 GHz Xeon, Linux):

| Players | Processor | Memory | The server sends |
|---|---|---|---|
| 4 | 1.2% of one core | 5 MB | 0.1 Mbit/s |
| 8 | 2.1% | 5 MB | 0.5 Mbit/s |
| 16 | 3.8% | 6 MB | 2.1 Mbit/s |
| 32 (calculated) | about 8% | about 7 MB | about 9 Mbit/s |

So almost any PC will do, an old one included. The upload of the internet line is the limit, because the traffic grows with the square of the number of players. A player's PC also flies all the others: about 0.3 to 1% of a core for each.

**More players later.** The dedicated server is the better base: it has no game to run next to it, usually more upload, and stays when somebody leaves. The messages now have room for 48 aircraft. Beyond about 32 the server should send distant aircraft less often or not at all; that is planned.

**Invites.** A host gets a code of 8 letters. On Discord a *Join* button can show it. The button opens a page that shows this document first.

**Coming:** flights over the internet through a relay, with encryption, so that players do not see each other's address. Hosts will be able to ban cheaters. How a banned player is recognised will not be published.

Details and measurements: [08-multiplayer.md](08-multiplayer.md).

## 8. Security and privacy

The full check, with what was found and repaired, is in [SECURITY.md](SECURITY.md). In short:

- **No IP addresses are logged or stored**, by the game or by the server. On a direct connection the PCs do need each other's address while they talk; it stays in memory and is never shown.
- **Your files stay on your PC**, in one folder. The menu can open it.
- **Internet use:** Discord, if you leave it on, and your own clip server, if you set one up. Nothing else.
- **No administrator rights,** no driver, no service, no start with Windows.
- **Registry:** untouched, unless you turn on *Join links*. That adds one entry for your own user, and turning it off removes it.

**To check your copy:** [SHA256SUMS.txt](../SHA256SUMS.txt) in this repository lists the released files. In PowerShell: `Get-FileHash .\ESDAC-0.19.0.zip`, and compare. The download on GitHub is packed by GitHub itself, so check the files inside it instead: `Get-FileHash .\ESDAC.exe`, and the same for the .dll and .pck files. You can also build the program yourself from the source.

## 9. What your PC needs

| | |
|---|---|
| System | Windows 10 or 11, 64-bit |
| Graphics | Vulkan or Direct3D 12. Developed for a GeForce GTX 970 at 1920 x 1080 |
| Processor | 4 cores. Tested on an Intel i5-4690K |
| Controls | Joystick strongly advised; pedals and throttle help. Mouse and keyboard work |
| Installing | None: unpack and start. To remove it, delete the folder |

## 10. Known limits

- One aircraft type, one map. Trees and buildings cannot be hit.
- Spins and some handling figures are not checked against measurements.
- Sound is made by calculation, and still sounds artificial.
- Only tested by a few people on a few computers.
- What we expect next is in [09-roadmap.md](09-roadmap.md). What changed is in the [changelog](../CHANGELOG.md).

## 11. Sources, rights and licence

- Figures come from wartime reports, manuals and factory drawings. They are read for their numbers and not included.
- Nothing is copied from, or traced after, any other game.
- Licence: GNU General Public License, version 3. You may use, change and share it; a changed version that you share must come with its source.
- Parts by others keep their own licences: [LICENCES.txt](LICENCES.txt). The program runs on the Godot Engine (MIT licence).
- Not made, approved or supported by The Boeing Company, Rolls-Royce, Discord, Anthropic or the makers of other simulators.

Questions or a fault found: open an issue at https://github.com/LandonGam3r/esdac/issues
