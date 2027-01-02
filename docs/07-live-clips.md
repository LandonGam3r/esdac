# Live clips in the Discord presence: feasibility (2026-12-28)

**Idea (LandonGam3r).** Show the game itself in the presence: a new clip of 5 to 15 seconds each time, slightly delayed, so that it reads as a continuing stream. Cinematic views of what just happened, taking turns with the telemetry when little happens.

**State:** built in 0.8.0. LandonGam3r saw the test clip of 0.7.2 move on PC and phone. Discord on a second screen stands still while its window is not active, so check on another device. Not measured yet: the cost on the GTX 970, and how fast Discord shows a new clip.

## What is known
| Question | Answer | Basis |
|---|---|---|
| Does the picture slot take moving pictures? | GIF and animated WebP: yes | Seen by LandonGam3r |
| Real video | Not listed by Discord for this slot | Discord documentation |
| Size of 15 s, 256 x 256, 12 pictures a second | WebP 180 to 250 KB in the sky, about 460 KB near the ground (from a 5 s sample). GIF 3.7 to 5 MB | Measured with the game's own pictures |
| Time to pack it | about 1.3 s on one core of the build machine | Measured |
| Upload | 12 to 31 KB a second | From the sizes |
| Pace | one clip in 15 s stays within Discord's 5 updates in 20 s | Known limit |

## Changed while building
- Always exactly 10 seconds behind instead of drawing a stretch afterwards: the second camera stays about a kilometre from the player, so ground, trees and clouds around it are there anyway.
- Smoke needs no recording: the graphics card moves it by its birth time, so an earlier clock gives the earlier smoke.
- Every picture is packed on its own, without comparing it to the one before. That makes 320 x 320 clips of 15 s 0.7 to 1.1 MB, larger than the first estimate, but needs no library.
- Host: Cloudflare KV instead of R2. R2 has to be ordered first; KV is in the free plan and removes old clips by itself.
- No glow for the clip camera: it left white blocks in pictures this small.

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

## One film (0.26.0)
`Clips._film` runs 10 seconds behind the flight and decides for each stretch: footage when a highlight comes within 10 seconds (within 5 while a card runs, which then has had at least 7), otherwise (Highlights) a card of up to 12 seconds from `cards.gd`. Cards use the same recorded moments as the footage, in a flat view without a world, always 192 x 192 at 8 pictures a second. `Presence.filming` keeps the pages of numbers and the news silent while the film runs; they come back when no clip has arrived for 45 seconds or without a clip server. `Presence.under` gives the second line, taken 8 seconds ago as well. Discord's web and phone apps stopped at a continuous stream of Full or Medium clips (LandonGam3r), so a continuous stream is always light. About 300 uploads an hour: the free 1,000 a day last for some three to four hours.

## Small picture and storage (0.27.0)
`Clips._small` films a 72 x 72 picture (`Cards._mini`) along with every clip. Both go up as one file: clip, small picture, "ESD2", length of the clip (little endian). The server gives `/c/<name>.webp` and `/c/<name>.s.webp`. It announces this with the header `x-film: 2` on an upload; only then does the game send pairs.

Storage: KV (binding CLIPS) takes 1,000 writes a day on the free plan, about four hours. An R2 bucket (binding FILM) goes first when it is there: 1 million writes a month without cost, but Cloudflare asks for a means of payment before R2 can be used. Give the bucket a lifecycle rule that deletes after one day. The owner's key is kept in whichever storage is in use, so the first game that sends after the change owns it.

## The timetable (0.28.0)
Every clip is shown 19 seconds (`Presence.LAG`) after its first picture was filmed. The next clip begins where this one ends, so on Discord each one is replaced exactly when it has been seen. `Presence.reel` holds the clips that wait. Together with the 10 seconds of the director, Discord runs about half a minute behind. The first clip of a session goes up at once. No clip is shorter than `Clips.SHORT`: in the log of 2027-01-02 Discord failed where clips followed each other after 2 to 5 seconds, while larger but slower ones in free flight were fine.
