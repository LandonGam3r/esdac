# Learning pilots (0.5.0)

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
