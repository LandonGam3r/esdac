# Multiplayer: research, design and state

*2026-12-30. Steps 1 to 3 of the build order are in 0.17.0, for the home network, with weather, the pilot's body and invite codes. Internet, encryption, CID and host takeover are not built.*

## Proposal in short
1. **Your own aircraft is always simulated on your own PC.** No input lag, whatever the connection.
2. **Every PC also flies the other aircraft with our own flight model** between two network updates. Late data then hardly shows.
3. **One small host program is the referee.** The same C++ code runs inside a player's game (no extra machine) or on its own without graphics (dedicated server).
4. **Traffic goes through a relay by default**, so players and hosts do not see each other's IP address.
5. **All of it lives in the C++ core**, not in Godot. Another engine, such as Unreal, can use it unchanged.

## Measured on our own P-51 model
Eight computer pilots in dogfights, 3 x 60 s for each row, calm air, 5% of packets lost, delay varying by 15%, values rounded as in a real packet (about 36 bytes). Error in metres between where an aircraft is and where another PC shows it: median / 95% / 99%.

| Delay one way | Updates a second | Straight line | Held turn | Own flight model |
|---|---|---|---|---|
| 30 ms | 10 | 0.07 / 0.36 / 0.77 | 0.00 / 0.01 / 0.04 | 0.00 / 0.00 / 0.01 |
| 60 ms | 10 | 0.14 / 0.56 / 1.03 | 0.00 / 0.03 / 0.07 | 0.00 / 0.01 / 0.01 |
| 100 ms | 10 | 0.28 / 0.91 / 1.44 | 0.00 / 0.06 / 0.14 | 0.00 / 0.01 / 0.02 |
| 150 ms | 10 | 0.51 / 1.48 / 2.12 | 0.01 / 0.12 / 0.29 | 0.00 / 0.02 / 0.07 |
| 150 ms | 30 | 0.36 / 0.87 / 1.11 | 0.01 / 0.07 / 0.14 | 0.00 / 0.11 / 0.28 |

- The nose direction is within 1.6 degrees in 99% of cases at 100 ms and 10 updates a second.
- More updates did not help our own model at long delays: catching up again and again ages its slow inner values. To be solved in the build; "held turn" is a cheap fallback for distant aircraft.
- Cost: 0.2 to 0.8% of one processor core for each remote aircraft (build machine).
- Not covered yet: human pilots, gusts, damaged aircraft, real internet connections.
- The simulation gave bit-identical flights from GCC and Clang on Linux after 60 s, but not when tuned for one processor type (-march=native). Windows was not compared. So the design does not depend on identical results.

Experiment: `native/experiments/net_predict.cpp`.

### Traffic, calculated at 10 updates a second
| Players | Each player receives | Host sends | Through a relay, an hour |
|---|---|---|---|
| 8 | 25 kbit/s | 0.2 Mbit/s | 0.1 GB |
| 16 | 47 kbit/s | 0.7 Mbit/s | 0.4 GB |
| 32 | 98 kbit/s | 3.0 Mbit/s | 1.5 GB |

## Techniques compared
| Technique | Verdict |
|---|---|
| Lockstep: send only the controls | No. Everyone waits for the slowest, and one differing bit ruins the match |
| Rollback (fighting games) | Not for whole matches: recalculating everything costs too much with many aircraft. We use its idea for single aircraft |
| Server simulates everybody, clients follow | Heavy host, and the player's own aircraft would need correcting |
| Each PC owns its aircraft, neighbours predicted by simple formulas | How many flight games appear to work. Good base, but shots miss by up to a metre or more |
| **Each PC owns its aircraft, neighbours predicted by the full flight model, host checks** | **Chosen** |

## Built and measured in 0.16.0
Several complete computers in one test program, each with its own clock and frame rate. Error between where an aircraft is and where another PC shows it at the same moment: median / 95% / 99%.

| Line | Aircraft | Error in metres | Clocks agree to |
|---|---|---|---|
| 1 ms | 2 | 0.01 / 0.02 / 0.02 | 0.1 ms |
| 30 ms, 1% lost | 4 | 0.02 / 0.08 / 0.12 | 1 ms |
| 100 ms, 5% lost | 4 | 0.07 / 0.27 / 0.39 | 2.6 ms |
| 100 ms, 5% lost | 8 | 0.08 / 0.27 / 0.37 | 2.0 ms |
| 40 ms there, 120 ms back | 2 | 5.5 / 6.4 / 6.5 | 40.6 ms |

These figures are larger than in the first experiment, because that one assumed clocks in perfect agreement. At 130 m/s one millisecond is 13 cm. The last row cannot be solved by any protocol: a difference between the way there and the way back cannot be measured. That is why the shooter's view decides a hit.

- One aircraft is 52 bytes, 20 times a second; those beyond 4 km half as often. About 16 to 73 kbit/s for each player with 2 to 8 aircraft.
- The ageing problem of the first experiment is solved: each remote aircraft has a copy that stands at the last certain moment and is only ever moved forward once.
- Code: `native/core/net.hpp` (no sockets, no engine), `native/net/udp.hpp` (the only file that touches addresses), `native/tools/server.cpp` (dedicated host), `game/scripts/together.gd`.

### The dedicated host, 0.17.0
Real clients with computer pilots over the loopback line, 15 s each (`native/experiments/server_load.cpp`, 2.3 GHz Xeon): 2 players 1.0% of a core and 4.5 MB; 4: 1.2%; 8: 2.1%; 12: 2.9%; 16: 3.8% and 5.7 MB. The server sent 0.03, 0.13, 0.53, 1.20 and 2.13 Mbit/s: about 9 kbit/s for each aircraft that each player sees. Not measured: Windows, more than 16 players, a real internet line.

## Shooting
Only "the trigger is pressed" is sent; every PC draws its own bullets from that. The shooter's PC reports each hit: which bullet path met the aircraft where. The host checks range, aim and rate of fire against its own picture and passes it on, and the target's PC applies the damage and tells everyone how the aircraft is doing. The host also refuses impossible speed and jumps, and ends the visit after too many. This makes cheating harder, not impossible: a player who hosts can cheat.

## Connection
- Candidate: Valve's GameNetworkingSockets (C++, BSD licence, encrypted, with peer-to-peer support). Kept behind one adapter of ours. Alternative: iroh 1.0 (addresses by key instead of IP), but it is Rust and needs a C++ bridge.
- Finding each other: a small Cloudflare Worker with invite codes.
- Relay: Cloudflare TURN, first 1,000 GB a month free at the time of writing. Direct connections succeed only 70 to 90% of the time in published figures, so a relay is needed in any case.
- If the player who hosts leaves, another can take over from the last saved state. Second step, after the basics work.

## Privacy: the rules this must meet
- Players choose a name. No account, e-mail or real name.
- We do not log or store IP addresses: not in the game, not in the host program, not in our own service. Logging at the company that runs our service is switched off. The honest wording is "we don't log or store", not "nobody can see": the owner of a service account could switch such a log on.
- Players and hosts do not see each other's IP address while the relay is used. A direct connection is a choice, and the game says beforehand that the other side can then technically see the address.
- An internet connection cannot exist without IP addresses: the relay company handles them while passing traffic on, under its own policy.
- For bans the game shows a computer ID (CID): a protected code that does not contain readable hardware or network data. It is a pseudonym, not full anonymity. The player is told and asked before the first online game. How it is made is deliberately not described.
- Bans have a reason, an end date where possible, and a way to appeal: computers and parts are resold.

## Build order
1. Done: packet format with version number, tests with delay and loss, two aircraft on one PC.
2. Done in code, not yet tried on two real PCs: host program, without graphics and inside the game.
3. Done: shots, damage, joining later, leaving.
4. Internet: invite codes, relay, encryption.
5. CID and bans. 6. Host takeover, more players.

Weather travels as one set of figures at the start; the time gives everyone the same wind. The pilot's body is calculated on his own PC; the others hear how strong and how awake he is.

## Sources
- Network models: https://mas-bandwidth.com/choosing-the-right-network-model-for-your-multiplayer-game/
- Direct connections: https://arxiv.org/abs/2604.12484 (70%), https://pinggy.io/blog/iroh_1_0_dial_keys_not_ips/ (about 90%, iroh)
- https://github.com/ValveSoftware/GameNetworkingSockets, https://iroh.computer/blog/v1
- Relay prices: https://developers.cloudflare.com/realtime/pricing/
- Unreal's own system: https://dev.epicgames.com/documentation/unreal-engine/introduction-to-iris-in-unreal-engine
- EDPB Guidelines 2/2023 on reading data from a user's device
