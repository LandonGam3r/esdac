# Security check

*30 December 2026, for version 0.17.0. Done by Claude, who also wrote the code, by reading it and by testing. It is not an independent audit. If you find a fault, please open an issue; for something that could harm players, use "Report a vulnerability" on the Security tab if it is there, or ask for a private channel without the details.*

## What the program can touch

| | |
|---|---|
| Files | Reads its own folder. Writes only in `%APPDATA%\Godot\app_userdata\WW2 Flight Test Bed` |
| Written there | Settings, logbook, squadron, flight log, pictures, clips, and small marks to recover after a crash |
| Registry | One entry under your own user, only if you turn on *Join links*; removed when you turn it off |
| Other programs | `reg.exe` for that entry. The game restarts itself once if a graphics driver failed |
| Rights | Those of a normal user. No service, no driver, no start with Windows |
| Internet | Pictures on GitHub (through Discord, plus one check whether they are there); your own clip server, if you set one up |
| Network | Multiplayer uses UDP. The host listens on port 47150, only while hosting |
| Discord | The local connection of the Discord program on the same PC |

## Personal data
- **We don't log or store IP addresses.** One source file handles them (`native/net/udp.hpp`); they stay in memory while a connection lasts, and are never written, shown or passed on.
- There is no account, no tracking and no crash reporting to us.
- The name you choose is sent to the other players in your flight and, with your record, stays on your PC.
- With Discord on, Discord shows your activity to the people that you allow in Discord. *Show on Discord* turns it off.
- Your own clip server runs at Cloudflare. Its operator sees what any website sees, including addresses. Cloudflare keeps logs for a Worker if you leave that on; you can turn it off in the settings of the Worker.

## Found and repaired in this check

| Found | Risk | Now |
|---|---|---|
| A stranger could send a greeting with somebody else's address, and the host answered that address for 6 seconds | Use of a host to annoy a third person | A place is given only after the visitor proves that he can read the answer. The host never sends more than it received |
| Thousands of false addresses could push real players out of the list | Players lose the flight | Players keep their place; only strangers make room |
| Connection keys came from a predictable source | Somebody on the same network could guess one and disturb a flight | Keys come from the random source of Windows |
| A player who flew into the ground could be thrown out for "impossible movement" | Annoying | A wreck may stop at once |
| The Windows library lacked one modern protection (Control Flow Guard) | Harder to stop an attack through an unknown fault | On, next to ASLR and DEP |

## Checked, nothing found
- **Passwords and keys in the source or its history:** none.
- **Packets:** every message is read with limits. Random and damaged packets were sent to a build that reports each memory error (AddressSanitizer and UBSan): no errors.
- **Impossible moves and hits** are refused by the host, and too many of them end the connection.
- **Join links:** only a code of exactly 8 letters gets through. Everything else in a link is ignored, and a link can never carry other start options.
- **Join page:** no scripts, a strict content policy, and the code is checked before it is shown.
- **Clip server:** accepts one key (192 random bits) and stores only its hash; checks size and type; clips disappear after an hour.
- **Files that we read back** (settings, logbook, squadron): damaged or foreign values are ignored.
- **Parts by others:** Godot 4.8 and its C++ binding, the current release. The core uses no libraries.

## Open: know this before you use it

| Open | What it means for you |
|---|---|
| The program is not signed | Windows SmartScreen warns. Compare the checksum of your copy with [SHA256SUMS.txt](../SHA256SUMS.txt) |
| Multiplayer is not encrypted | Others on the same network could read or disturb the traffic. Use it on a network that you trust |
| The host decides | A player who hosts with a changed program can cheat. Fly with people you trust, or use a dedicated server |
| The key of your clip server is readable text in `settings.json` | Anyone who can read your files can use it. Do not share that file |
| The picture address of the clip server is public | Anyone who knows it can let it draw cards. It costs a little of your free allowance; it gives access to nothing |
| No outside expert has looked at it | Treat it as a hobby project |

## Kept up
Before every release: `tools/test_native.sh`, `tools/test_game.sh`, the sanitizer build after changes to packets, a look at new versions of Godot, and new checksums. See [MAINTENANCE.md](MAINTENANCE.md).
