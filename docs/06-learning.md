# Learning pilots

## The squadron (0.6.0)
**Who.** 24 invented pilots. Each has a brain of 177 numbers (below), and a body: how quickly they see and decide, how steadily they aim, how much g they pull. The body is given at birth and comes out with experience. There is no preset skill: skill is brain, body and experience together, and the rating (Elo, as in chess) shows the result.

**How they learn.** Two kinds of fights run on spare processor cores, without pictures:
- League: two pilots of about the same rating fight; ratings and records change. After every 150 of these the weakest retires, unless they once fought the player, and a newcomer takes half of their brain from each of two of the best.
- Practice: a pilot tries a small random change, or moves a little towards a better pilot. The old and new version fly the same fights, up to 24 pairs. The change stays only when it is clearly better.

**Before a dogfight** the game picks pilots at random. Each looks at their record, the rating and how the last fight with you went, and chooses how hard to fly: pull, firing range and when to break off.

**Your fights** count in their records and in who retires. They do not teach a pilot anything directly yet.

**Result (2026-12-27).** After about 50 minutes on two cores (30,477 fights, 1,284 changes tried, 106 kept, 6 pilots retired), the six best against the written rules. Same body for both, 300 fights per level that were never used in training, most of them undecided after 130 seconds:

| Skill of both bodies | Squadron won | Rules won | Hits given, taken |
|---|---|---|---|
| 0.45 | 86 | 17 | 3302, 535 |
| 0.75 | 47 | 29 | 1145, 548 |
| 1.00 | 53 | 34 | 1173, 915 |

The single pilot of 0.5.0 lost at the highest level and took five times as many hits as it gave. What changed: hits count more in the score, a pilot learns against many different others, and a change must prove itself on 24 pairs of fights.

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
