# Multiplayer: research and proposed design

*2026-12-30. Research only. Nothing here is built yet.*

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

## Shooting
Bullets are not sent one by one. A burst is sent as start time, gun state and a random seed; every PC then calculates the same bullets. The shooter reports a hit, the host checks it against its own picture and passes it on, and the target's PC applies the damage. The host also refuses impossible speed, turn, ammunition and rate of fire. This makes cheating harder, not impossible: a player who hosts can cheat.

## Connection
- Candidate: Valve's GameNetworkingSockets (C++, BSD licence, encrypted, with peer-to-peer support). Kept behind one adapter of ours. Alternative: iroh 1.0 (addresses by key instead of IP), but it is Rust and needs a C++ bridge.
- Finding each other: a small Cloudflare Worker with invite codes.
- Relay: Cloudflare TURN, first 1,000 GB a month free at the time of writing. Direct connections succeed only 70 to 90% of the time in published figures, so a relay is needed in any case.
- If the player who hosts leaves, another can take over from the last saved state. Second step, after the basics work.

## Privacy: the rules this must meet
- Players choose a name. No account, e-mail or real name.
- The game, the host program and our own service never write an IP address to a log or a file.
- Players and hosts do not see each other's IP address while the relay is used. A direct connection is a choice, and the game says beforehand that the other side can then technically see the address.
- An internet connection cannot exist without IP addresses: the relay company handles them while passing traffic on, under its own policy.
- For bans the game shows a computer ID (CID): a protected code that does not contain readable hardware or network data. It is a pseudonym, not full anonymity. The player is told and asked before the first online game. How it is made is deliberately not described.
- Bans have a reason, an end date where possible, and a way to appeal: computers and parts are resold.

## Build order
1. Packet format with version number, tests with delay and loss, two aircraft on one PC.
2. Host program, without graphics and inside the game. Two PCs at home.
3. Shots, damage, joining later, leaving.
4. Internet: invite codes, relay, encryption.
5. CID and bans. 6. Host takeover, more players.

Weather comes next. The packet format reserves room for it: one seed and the time give everyone the same wind. The same holds for the pilot's body.

## Sources
- Network models: https://mas-bandwidth.com/choosing-the-right-network-model-for-your-multiplayer-game/
- Direct connections: https://arxiv.org/abs/2604.12484 (70%), https://pinggy.io/blog/iroh_1_0_dial_keys_not_ips/ (about 90%, iroh)
- https://github.com/ValveSoftware/GameNetworkingSockets, https://iroh.computer/blog/v1
- Relay prices: https://developers.cloudflare.com/realtime/pricing/
- Unreal's own system: https://dev.epicgames.com/documentation/unreal-engine/introduction-to-iris-in-unreal-engine
- EDPB Guidelines 2/2023 on reading data from a user's device
