# Live clips in the Discord presence: feasibility (2026-12-28)

**Idea (LandonGam3r).** Show the game itself in the presence: a new clip of 5 to 15 seconds each time, slightly delayed, so that it reads as a continuing stream. Cinematic views of what just happened, taking turns with the telemetry when little happens.

**State:** not built. First test in 0.7.2: a ready-made clip (media/clips/sample.webp), started from the Discord lab.

## What is known
| Question | Answer | Basis |
|---|---|---|
| Does the picture slot take moving pictures? | GIF yes (seen by LandonGam3r). Animated WebP yes according to Discord's documentation for web addresses | To be confirmed with the test clip |
| Real video | Not listed by Discord for this slot | Discord documentation |
| Size of 15 s, 256 x 256, 12 pictures a second | WebP 180 to 250 KB in the sky, about 460 KB near the ground (from a 5 s sample). GIF 3.7 to 5 MB | Measured with the game's own pictures |
| Time to pack it | about 1.3 s on one core of the build machine | Measured |
| Upload | 12 to 31 KB a second | From the sizes |
| Pace | one clip in 15 s stays within Discord's 5 updates in 20 s | Known limit |

## Design
1. **Record:** the game keeps the last 20 to 30 s of states (the replay already does this).
2. **Direct:** because it is delayed, the director knows what is coming: a kill, a hit, a loop. It scores each stretch and picks the camera for it (fly-by, chase, from the enemy, along a bullet). Below a set score the telemetry pages show instead.
3. **Draw:** a second small view of 256 x 256 at 12 pictures a second.
4. **Pack:** Godot writes single WebP pictures; an animated WebP is those pictures in a simple container, so no library is needed. On a thread of its own.
5. **Deliver:** upload under a new name each time (Discord keeps a copy of every address), then send the address. Old clips are deleted.

## Risks
- **Hosting:** needs a public https address that accepts uploads from the PC with a secret key. The key stays in the player's settings, never in the repository. GitHub is no option: every clip would be a commit.
- **Graphics card:** the GTX 970 is the limit already. A second view costs an unknown amount; measure first, lower the pace or drop clips when the frame rate falls.
- **No seamless stream:** each clip repeats until the next one is loaded by the viewer. Expect a small jump at each change and a delay of 20 to 30 s.
- **Public:** anyone with the address can see a clip while it exists.

## Order of work
1. Test clip on Discord (0.7.2). 2. Choose the host, upload the same clip by hand, measure how fast it shows. 3. Second view on the GTX 970, measure. 4. Highlights only: a clip after a kill or manoeuvre. 5. Continuous, with the director.
