# Learning pilots

## The squadron (0.6.0)
**Who.** 24 invented pilots. Each has a brain of 177 numbers (below), and a body: how quickly they see and decide, how steadily they aim, how much g they pull. The body is given at birth and comes out with experience. There is no preset skill: skill is brain, body and experience together, and the rating (Elo, as in chess) shows the result.

**How they learn.** Two kinds of fights run on spare processor cores, without pictures:
- League: two pilots of about the same rating fight; ratings and records change. After every 150 of these the weakest retires, unless they once fought the player, and a newcomer takes half of their brain from each of two of the best.
- Practice: a pilot tries a small random change, or moves a little towards a better pilot. The old and new version fly the same fights, up to 24 pairs. The change stays only when it is clearly better.

**Before a dogfight** the game picks pilots at random. Each looks at their record, the rating and how the last fight with you went, and chooses how hard to fly: pull, firing range and when to break off.

**Your fights** count in their records and in who retires. They do not teach a pilot anything directly yet.

**Result for 0.7.0 (2026-12-27).** The aircraft rolls differently since the measured ailerons, so the squadron trained on for 30 minutes (14,694 fights). On 300 new fights per level the six best win 81 to 14 at skill 0.45, 37 to 26 at 0.75, and 25 to 31 at full skill, against 83 to 18, 37 to 27 and 27 to 30 before: no real difference. At full skill they are about even with the written rules, and most fights between equals end undecided.

**Result for 0.6.1 (2026-12-27).** Trained again for 45 minutes on two cores (26,303 fights, 1,088 changes tried, 78 kept, 4 retired) after a mistake in the shared rules was fixed. The six best against the written rules, same body, on fights not used in training:

| Skill of both bodies | Squadron won | Rules won | Hits given, taken |
|---|---|---|---|
| 0.45 | 90 | 14 | 9029, 942 |
| 0.75 | 40 | 33 | 4210, 1613 |
| 1.00 | 40 | 29 | 3916, 1516 |

300 fights per level (50 different starts for each of six pilots). Most stay undecided after 130 seconds. At 0.75 and 1.00 the lead in wins is small enough to be chance; the lead in hits is clear.

**A lesson about cheating.** LandonGam3r trained the 0.5.0 pilot further on his own PC. The result won 60 to 23 against the rules without landing one hit: it had learned to lure others into the ground. The rule for pulling out of a dive used sink speed squared instead of the full circle, so it began up to half too late in steep dives, and did not allow for rolling upright. With the rule fixed, that same pilot loses 0 to 28. Results from before 0.6.1, the tables of 0.5.0 and 0.6.0 included, were partly decided this way. Always look at how a pilot wins, not only how often.

## The brain and the first training (0.5.0)

**What it is.** The written pilot (native/core/ai.hpp) decides by rules. A trained pilot is that same pilot with 20 of its choices (distances, aggression, when to break, how far ahead to aim) turned into adjustable numbers, plus a small neural network (14 inputs, 8 nodes, 5 outputs) that nudges where it points and how hard it pulls. That makes 177 numbers. With all of them at zero it is exactly the written pilot, so training starts from something that can already fly. It cannot cheat: it still only moves stick, pedals, throttle and trigger of the same aircraft.

**How it learns.** `train_pilots` runs fights without graphics. Each round it tries 12 small random changes and their mirror images on the same fights, then moves a little towards what won (an evolution strategy). It fights the written rules and earlier versions of itself. Every 10 rounds it takes an exam of 96 fights and is saved only when it beats its own best.

**How it is judged.** `train_pilots test file 400` uses fights that were never used in training or in the exam. Results are in CHANGELOG.md. Judge by that, not by the exam: picking the best of many exams flatters.

**First result (2026-12-27).** 45 minutes on two processor cores, 31,776 fights, kept from round 70. On 400 new fights per level, most of which end undecided after 130 seconds:

| Skill | Trained won | Rules won | Hits given, taken |
|---|---|---|---|
| 0.45 | 72 | 31 | 910, 354 |
| 0.75 | 60 | 46 | 554, 692 |
| 1.00 | 52 | 56 | 320, 1684 |

The exam had said 21 to 6. So the exam is too small, and it is taken at one skill only (0.85). Fix both before the next long training.

**Next ideas.** A larger network with memory; learning in pairs; opponents that copy how the player flies, from replays; more kinds of aircraft in training.
