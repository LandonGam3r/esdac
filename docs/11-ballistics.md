# Following a round from the belt to the target

*Requirements and plan, 1 January 2027, from Landon's idea. Starts after the P-51D and the Bf 109 K-4 are as far as they can go. Nothing of this is in the game yet.*

## What it must do
| No. | Requirement | Done when |
|---|---|---|
| B-1 | In slow motion, pick one round and follow it: ammunition box, belt, feed, chamber, barrel, air, target, and where it or its pieces end | One unbroken shot in a replay, for each gun in the game |
| B-2 | Rounds and guns at 1:1 in size and weight: .50 M2 with its M8 and M20 rounds, 13 mm MG 131, 30 mm MK 108 | Each measure has a source or is marked as an estimate |
| B-3 | Every part that can be hit has a material, a thickness and a state (bent, cut, holed) | Skin, ribs, spars, armour, glass, tanks, engine block and pilot's seat of both aircraft |
| B-4 | The picture shows what was calculated, no canned effects | The hole, the bend and the pieces on screen come from the numbers in the data overlay |
| B-5 | The flight itself stays smooth | Frame time in flight no more than 1 ms longer on the GTX 970 |
| B-6 | The same hit gives the same result in flight, replay and slow motion | A replay test compares them |

## The main idea: two calculations of one event
At normal speed nobody can see a plate being pierced: it takes about a ten-thousandth of a second. So the game does not have to draw it then, only to know how it ends.

1. **In flight, the quick answer.** Each hit is a chain of plates and parts on the line of the round. For each one a formula from firing trials gives the speed and weight left, the turn, and the pieces behind it. Microseconds of work. This decides what breaks.
2. **In slow motion, the full picture.** Flights are already stored so exactly that they can be repeated bit for bit. When you follow a round, only the half metre round the hit is calculated again, with thousands of small elements and steps of a fraction of a microsecond. That takes longer than the event, which is fine: time is slowed 1,000 to 100,000 times anyway, and it can be worked out while the round is still on its way.
3. **They must agree.** The full calculation is held to the quick answer at the end (speed left, size of the hole). If they differ much, one of them is wrong, and a test says so.

## How it compares
BeamNG: weightless springs ("beams") between points with mass, the whole vehicle, about 2,000 steps a second, always. Good for bending a car. A bullet moves 40 cm in one such step, so it would jump through the whole cockpit wall. Ours calculates a small place, for a short time, in far finer steps, and only when somebody looks.

## Steps
| Step | Content | Proof |
|---|---|---|
| 1 | **Rounds and materials as data.** `data/rounds.js`, `data/materials.js`: 24S-T Alclad, 75S-T, chrome-molybdenum steel, armour plate, German dural (3116/3125), armoured glass, rubber of tanks, cast alloys of the engines | Table with source for each number |
| 2 | **Quick answer.** The chain of plates; tumbling; ricochet; pieces; incendiary flash; fuze and mine shell as a pressure wave with fragments instead of one radius | Compared with published trials (Project THOR report 47 and FAA plate trials); hits to bring down an aircraft compared with wartime studies |
| 3 | **Gun and belt.** The box, links, feed, bolt, chamber and barrel of each gun as moving parts; pressure and speed along the barrel | Rate of fire and muzzle speed come out of the calculation |
| 4 | **The camera.** Follow a round, choose it from the replay bar, stop, turn round it, and see through the metal; F7 shows the sums | One shot from box to target |
| 5 | **Full picture, one plate.** A round through one skin panel, on the processor first, then on the graphics card | Hole and bend against photographs and formulas |
| 6 | **Full picture, the aircraft.** Spar, tank, engine, armour, glass; the bends stay on the aircraft afterwards | Structure strength in `airframe.hpp` follows the same damage |

Steps 1 and 2 also improve the ordinary game: today a hit lowers the health of a part, and the burst of the mine shell is one estimated radius.

## What it costs
- **Computer:** in flight almost nothing extra. In slow motion the GTX 970 gets a few thousand elements; a better card gets more, with the same outcome.
- **Main risk:** step 5 and 6, calculating metal that tears. It is the least certain part. If it fails, steps 1 to 4 still stand by themselves, with holes and bends shaped from the quick answer.
- **Not claimed:** the accuracy of a laboratory. Every number is either sourced or marked as an estimate, as everywhere in this project.

## Where the numbers come from
- Project THOR technical report 47 (1961): speed and weight left after steel fragments pass through metals, among them aluminium alloys. DTIC AD0322781, public.
- FAA reports DOT/FAA/AR-01/27 and AR-03/37: pieces through aircraft skin and 2024-T351 plate. Public.
- Watertown Arsenal reports on .50 armour piercing rounds against plate, 1943 to 1945. DTIC, public.
- Still to find: drawings and firing tables of the MG 131 and MK 108; a wartime study of hits on fighters; strength of the German alloys.
- From games: nothing. Their files stay closed.
