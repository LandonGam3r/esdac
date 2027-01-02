# Changelog

## 0.29.0 (2027-01-02)
The P-51 flies exactly as before. The K-4 flies as before; its engine can now be started from cold.
**Bf 109 K-4**
- **Cockpit after the handbook.** Nearly all of the 72 numbered items of its cockpit drawing are there: power lever box, hand wheels for tailplane and flaps, tail wheel lock, starter and gear switches, circuit breakers, breathing regulator with hose, radio boxes, rudder pedals, stick KG 13 A. Its dark grey (RLM 66) was nearly black by mistake.
- **F4 shows all layers now:** Stress, with the same elements that the simulation works out (one spar, 13 ribs, eight frames, about 10,000 rivets), and Engine: a DB 605 hanging upside down with every piston moving, its blower on the left side and the cannon through the propeller hub.
- **Two triggers:** J fires only the machine guns, Y only the cannon; the usual trigger fires everything. Both can go on joystick buttons. Rounds are shown apart.
- **Cold start:** two men turn the flywheel for five seconds, then it is let in.
**P-51D**
- **Cockpit finished:** pedestal with trim wheels and flap handle, throttle box, front and right switch panels, canopy crank, radio, breathing regulator, floor with fuel cock, heel plates and hand pump, new pedals, and small plates that can be read. After the manual's figures.
**Both**
- Light inside a cockpit comes from the part of the sky that is seen there, without the blue shine on the floor.
- **No more dots along shadows.** Their soft edge was made of random dots. The new edge is clean and costs the graphics card less.

## 0.28.0 (2027-01-02)
The flying of both aircraft is unchanged. After LandonGam3r's test of 0.27.0.
- **Discord: every clip has its own moment.** A clip used to go up as soon as it was ready and threw out the one that was still running, in a battle every 2 to 5 seconds. Now each clip shows exactly as long as it lasts, at least 7 seconds, and the film of a flight is shown to its end.
- **Words are in the picture.** Discord changes text at once but fetches a picture later. The text beside the film now says only what does not change during a flight.
- **Five new cards:** stress in the airframe bay by bay, score with hit percentage, electrical system, starting the engine, gliding. The old air card became two: Atmosphere (pressure, outside air temperature, dew point, density altitude, freezing level, cloud base) and Wind and turbulence.
- **Land is there before you are.** It is asked for well ahead, and hedges grow out of the ground at the edge of their band. At 190 m/s and 60 m height no square was late; before, 1 in 250 of the far woods was.
- **Lighter woods:** shadows of trees come from a simple crown, and closed crowns no longer count as see-through. Close to a wood that saves up to 1.5 million triangles in the shadows.
- The data screen closes when another flight starts.

## 0.27.0 (2027-01-02)
The flying of both aircraft is unchanged.
- **Smoother low over woods.** Two causes, both found in LandonGam3r's log. The camera that films for Discord drew all the player's trees again, twelve times a second; it now has woods of its own of 15 triangles a tree. And empty squares of land were never forgotten, so the work per picture grew from 2 to 9 ms in a quarter of an hour (0.24 to 0.26).
- **Thirteen moving cards** on Discord: instruments, opponent, load, forces, engine, around the aircraft, energy, pilot, what the computer pilot decides, hands and feet, cylinders, systems, and the air here. A full round takes about three minutes.
- **The small picture is live too:** bank, load and victories of the same moment. It travels in the same upload. Needs the new server/live-card.mjs; with the old one there is no small picture, so that nothing covers the film.
- Cards last 15 seconds: about 240 uploads an hour. The server can use an R2 bucket (binding FILM) for far more clips a day.

## 0.26.0 (2027-01-02)
The flying of both aircraft is unchanged.
- **Discord is one film now** (LandonGam3r's idea). Everything it shows runs 8 seconds behind the flight, so pictures, words and instruments belong to the same moment. Telemetry is no longer text that changes: between highlights the film shows moving instruments, load on the airframe, engine, the sky around the aircraft and the pilot's heart. A highlight cuts a card short, because the film knows that it is coming.
- **Continuous clips are always light.** Full and Medium are for Highlights.
- **K-4 wheels lie inside the wing.** The hinge of the leg sat 8 cm below the lower skin. The covers are now cut out of the skin itself, and the model script refuses to build when anything hangs out.
- **Steadier picture:** trees are worked out on another processor core, closed crowns replace loose twigs at middle distance below High, and a coarser picture is taken back when it brings nothing.
- **Calmer ground:** grass and soil from the air without the grain, leaves without red and purple specks, village gardens of different sizes.
- The flight log names how long each step of a picture takes, and what stood out in the slowest one.

## 0.25.0 (2027-01-02)
After Landon's third flights in the Bf 109 K-4. The flying of both aircraft is unchanged.
- **Nose:** the propeller hub comes to a point, with the mouth of the 30 mm cannon in a rounded lip.
- **Wheels** lie flat in the wing when they are up, under a long flat bulge. Hinge, leg and the lean of the wheels follow the handbook (part 2, figures 1 and 2). New covers, rims and shock struts.
- **Tail** made again from the handbook (part 3, figures 2 and 6): rounded fin and tall rudder with trim tab, tailplane with balance horns on the elevators, and a body that ends at the rudder.
- **Hood** made again (part 1, figures 1, 6 and 7): nearly upright sides, two rails, flat roof, glass above the windscreen, the last frame lying on the slope of the spine. The pilot sits under it, and wears his own clothes again: his vest had the colour of skin.
- **Clouds** are drawn at the size that the quality asks for. Since 0.10.0 they had one fixed size, because the line that sets it stood behind a comment sign. That left a pattern of dots at every quality but Ultra.
- **Calmer landscape:** less sharpening when the game draws at a lower resolution, and it returns to full sharpness within seconds when the graphics card has room, no longer after minutes.
- **Trees:** the finest forms reach less far on lower quality and when the card cannot keep up.
- **Live clips:** in a continuous stream ordinary flight is sent light; the chosen quality is for clips in which something happens.

## 0.24.0 (2027-01-01)
After Landon's second flights in the Bf 109 K-4. The flying of both aircraft is unchanged.
- **Guns fire from their barrels.** The glowing streak behind a tracer was always 16 m long, also just after the shot, so it ran back through the cockpit. It now never reaches back past the muzzle, in both aircraft and in live clips. The flash sits at the barrel in the picture itself and lasts a little longer; the 30 mm cannon's is larger.
- **The K-4's sight ring stands over the middle of its glass.** The pilot's eye was 2 cm left of it.
- **Woods cost a fraction.** Each tree within 1.5 km went to the graphics card in up to three forms and was thrown away there. Each form is now sent only for its own band of distance. Low over a large wood: 31 million triangles a picture became 4 million, with the same view. Very likely the cause of the slow pictures near the ground; to be confirmed with the flight log.
- **Clouds without the pattern of dots,** and a lighter ground (random numbers looked up instead of worked out).
- **The K-4's skin has relief:** rivets, joints and slightly uneven plate catch the light, and paint is worn where people walk.
- No more speckles on the bars of its windscreen, no thin dashed lines on the sea.
- The flight log now says how many triangles each picture had.

## 0.23.0 (2027-01-01)
Everything here is about the Bf 109 K-4, after Landon's first flights in it. The P-51 flies exactly as before, proven bit for bit.
- **The sight is free.** The side view we had traced is a sketch and makes the body 17% too deep and the hood too flat; the cowl stood 2 cm above the pilot's eye. Body, windscreen, hood, firewall and seat now follow the handbook's own fuselage drawing (part 1, figure 1). The cowl is 12 cm below his eye.
- **Take-off is possible.** Three faults of ours made it far too hard: the wing with flaps stalled while the tail was still down, an aileron that went down helped its wing to stall, and the tail wheel steered with the pedals. The real one is locked by a lever. New is the propeller's wash on the wing, which gives back part of the torque. The legs are 18 cm longer, which gives 13 degrees nose up on the ground. Somebody who reacts a third of a second late now gets off at about 193 km/h with the stick in the middle and half a pull at 180.
- The flight starts on the runway with 20 degrees of flap.
- **No more smoke in the cockpit** when the guns fire, and the muzzles sit where they are on the cowl.
- **Guns of its own by ear:** the MK 108 thumps, the two MG 131 rattle close ahead. Before, the K-4 borrowed the P-51's .50.
- Removed: a piece of the P-51's cockpit that hung under the belly. New: real wheel wells, bulges over the guns, a better oil cooler bath.

## 0.22.0 (2027-01-01)
- **The Bf 109 K-4 flies.** Choose it in the menu for a take-off, free flight or a dogfight, for you and for the enemy; in the AI battle each team has its own choice.
- **Shape:** flaps, ailerons, elevators, rudder, radiator flaps, slats that come out by themselves near the stall, and wheels that fold outwards with the wheel flat in the wing. Paint in RLM 74, 75 and 76, worked out by the graphics card. Every wing section can be holed, stripped or shot off, as on the P-51.
- **Cockpit** after figure 1 of its handbook, part 9A: fifteen gauges at their measured places with German scales, Revi 16B sight, cover of the 30 mm cannon between your legs, hand wheels for flaps and tailplane.
- **Engine:** one lever for boost and propeller. War emergency power injects water-methanol: 75 litres, ten minutes at a time. Without it, full boost destroys the engine; the display warns.
- **Computer pilots** know its guns, their fall of shot and its engine. What they learned in the P-51 helps them in the K-4 too (15 against 5 won from the written rules).
- **First sound of the DB 605:** its own propeller, gear and blower, no gun whistle. Not yet compared with a recording.
- Fixed in the K-4 before anybody flew it: it idled at 1,650 rpm, pulled up by itself, and its tail wheel stood 70 cm too far forward.
- Not for the K-4 yet: cold start, hangar, multiplayer, F4 layers for stress and engine. Its systems show as simple blocks.
- Plan: [following a round from the belt to the target](docs/11-ballistics.md).
- The P-51 flies exactly as before, proven bit for bit.

## 0.21.0 (2027-01-01)
- **The stick stops where your arm would.** An average pilot pulls 91 lb with one hand with the stick in the middle and less with it near his body, pushes 76 and moves it 35 sideways (NACA measurements of 1936). Up to that force the stick in the aircraft goes exactly where your joystick is; past it, it goes no further. The screen says "Stick at his limit" with the pounds, and F7 shows them for stick and pedals at any moment.
- **Engine sound outside fitted to recordings.** Fly-pasts of the synthesis are compared in numbers with recordings of real Mustangs. The mean error over the thirds of an octave went from about 8 to 6 dB. No two combustions are alike any more, so that the higher tones dissolve in noise as in reality; the fuselage hides the far row of exhausts; much less hiss.
- **The whistle has measured pitches** now: about 1,060 Hz and a weaker one near 1,470. The recording also proves that it is air and not the supercharger.
- **Bf 109 K-4, first stage** (not in the game yet): flight and engine on the test bench, 599 km/h at sea level against 595 reported and 702 to 705 km/h at 7,500 m against 710. Slats, fluid-coupled blower, one-lever engine and trimming tailplane. The P-51 flies exactly as before, proven bit for bit.

## 0.20.0 (2027-01-01)
- **Breaking by violent stick use** was too easy, for three reasons, now fixed:
  - The pilot's arm moved at full speed whatever the air pushed back. It now slows down as it nears what it can hold, as a muscle does.
  - Lift sat too far out on the wing near the stall, which bent it too much. It is now spread by Schrenk's method (NACA TM 948), and the wing breaks near 90,000 lb in flight as well as on the test bench.
  - What is left is real: 6.6 g is allowed at our weight, and the wing breaks near 9 g. Below about 500 km/h, full stick in any direction no longer breaks anything; full stick to and fro at 600 km/h still costs the tail.
- **K-14 gyro sight**, after figure 98 of the parts catalogue, in place of the earlier simple sight. The dot moves with the real gyro rule and shows the lead; six diamonds frame the enemy's span. F8: gyro, both or fixed. Page Up and Page Down turn the range grip, or leave it to the help (Settings). Checked on turning targets: within 8 mils up to its limit of about 100.
- **The Mustang's whistle:** two notes from the gun muzzles and the blast tubes, when the nose comes up at speed. Silent in level flight. The gun ports on the model are right now: the inner gun sits back in its tube.
- The airframe groans in the cockpit when a part is heavily loaded, and a warning shows above 80%.
- The flight log notes what broke, at which speed and load.
- New intro and logo.
- Research: [which Bf 109](docs/10-bf109.md).

## 0.19.0 (2026-12-31)
- **AI battle** (menu): computer pilots of the squadron fight each other, 1 to 4 on each side, and you look on. Follow anybody from the cockpit, chase, fly-by or target camera, or let the director choose. Replay, slow motion, halting time and every F4 layer work for whoever you follow. Ratings do not change here.
- **Free camera** (5), in AI battles and in every replay: right mouse turns, W A S D move, Q and E go down and up, Shift is faster, F3 makes it stand still or travel along. It also moves while time is halted.
- **Data overlay** (F7), in every flight: 1. the sums of the air and the forces with their numbers filled in, arrows on the aircraft, and stick against surface; 2. engine, structure and pilot; 3. what a computer pilot sees, wants and decides, and what his learned brain adds.
- Rudder: the pedal force that a pilot can hold now comes from flight tests of the Mustang III (R&M 2317, table 5.1). Above about 400 km/h more rudder is possible than before: at 650 km/h 41% instead of 23%.
- Flight help has a new choice, **Light**: the stick moves elevator and ailerons directly, and the help only does the feet. With full help the stick asks for a turn, so the elevator moves only as far as that turn needs. Your earlier choice is kept.
- On the ground, standing still or rolling slowly, stick and pedals move the surfaces directly, also with help.
- The rudder was drawn 1.4 degrees short of its real 30 degrees. All drawn travels are now exact.
- Hangar: "My joystick and pedals move them", with the angles in degrees.
- Fixed: the pink fan on the map. The track was drawn back to the aircraft after every point.
- Fixed: live clips now show the Airflow layer, the Pilot layer with his body and heartbeat, and the map.
- Computer pilots pull out of dives earlier when the ailerons are heavy.
- The land is a file of its own (ESDAC-land.pck), and the game can be downloaded from GitHub: see the README.

## 0.18.0 (2026-12-30)
- The pilot's seat from the parts catalogue (figures 102 and 103): dished pan, back frame of bent tube, braces, two support tubes with lifting springs, armour plate, round head rest, cushions and harness. Visible from the cockpit, from outside and in the hangar. Shapes follow the catalogue; sizes are read by eye.
- A real figure of the pilot in the gear of late 1944: helmet, goggles, oxygen mask with hose, scarf, jacket, life vest, parachute harness, gloves and boots. His hands lie on stick and throttle and his feet on the pedals.
- Pilots turn their heads towards the nearest aircraft. When one faints or dies, his head falls forward, also for the other players in multiplayer.
- The start intro is made again and shows the seat and the pilot.

## 0.17.0 (2026-12-30)
- Weather: four scenes (calm morning, summer afternoon, fresh wind, rough front) with wind that changes with height, gusts, thermals, wind over hills, and clouds that drift with it. Everyone in a multiplayer flight has the same air.
- Map (F6): land, wind at a chosen height, rising air, clouds, and all aircraft.
- F4 has two new layers. *Airflow* shows how the air moves round the aircraft and where each part lifts or stalls. *Pilot* shows his heart, blood, oxygen and wounds.
- The pilot has a body: load drains his sight and then his consciousness, thin air dulls him, wounds bleed and weaken arms and legs. Computer pilots have the same body. Anti-g suit as from autumn 1944. This replaces the simple blackout.
- Your record and the leaderboard: sorties, hours, kills, landings, last flown, and a rating among the pilots of the squadron. Saved on your PC only.
- Multiplayer: invite codes, and a Join button on your Discord profile that leads to the technical document first. Join links can open the game, if you allow it.
- Security check of the whole program: docs/SECURITY.md. A host can no longer be used to send traffic to a third person, strangers cannot push players out, and connection keys come from the random source of the system.
- Fixed: a player who flew into the ground could be removed for "impossible movement".
- Fixed: aircraft that start in the air now start with the wind.
- Technical document (docs/TECHNICAL.md) and plans (docs/09-roadmap.md).
- Players need this version to fly together: the messages changed.

## 0.16.0 (2026-12-30)
- Multiplayer, first version, for the home network (menu > Multiplayer). Host a flight or join one; flights on the network appear by themselves. Up to 8 players when a player hosts.
- Practice alone: one computer opponent who really comes in over the network code, behind a line you can make as bad as you like.
- Everyone's own aircraft is simulated on his own PC. The others are flown by the full flight model between updates. Hits are decided by what the shooter saw, checked by the host, and the damage is worked out on the target's PC.
- `esdac-server.exe`: a dedicated host without graphics. It prints names, never addresses, and writes no files.
- During a multiplayer flight time cannot be slowed or replayed, and the flight goes on behind the menu.
- No IP address is saved or shown. The traffic is not encrypted yet: use it only on a network you trust.

## 0.15.0 (2026-12-30)
- Hangar, in the menu: walk round the aircraft, cut it open from the nose, side or top, take it apart, and move gear, flaps, stick and rudder. Run the engine there at real speed or up to 500 times slower. Click any part for its name, its source and its load now; 993 parts are in a searchable list. A flight in progress waits.
- Radiator duct and rear of the scoop from the factory drawing (102-00008). The scoop is now one shape down to its exit door, and the door moves with the coolant temperature. The coolant radiator sat 13 in too far forward and the oil cooler 15 in; both, their pipes and their hit boxes are now where the drawing puts them. The systems layer shows the air going in cool and coming out warm.
- Rudder: at full pedal the fin and rudder stalled far too early in the physics, so the pedal lost its strength when it was needed most. Corrected.
- Landing with flight help: it no longer lets go of the steering when the wheels bounce, it steers along the ground track, straightens the nose just before touching down, and uses the toe brakes. Tested in calm air, side wind of 3 and 5 m/s, crooked and firm touchdowns.
- Tyres: the sides faced the wrong way, so you looked through them. New rubber with sidewall, tread and dust, and the tyre flattens where it meets the ground.
- Live clips: "Clip quality" replaces "Light clips" and has a step in between, 256 x 256 at 10 pictures a second. Your old choice is kept.
- The paint sheet of the fuselage is larger. The scoop has its own joints and rivets, and the strip at the wing root lost its wrong green patch.
- The flight log notes each touchdown: speed, sink, angle to the path.

## 0.14.0 (2026-12-30)
- The nose follows the factory drawing of the cowl front (102-00009): the wide intake mouth under the spinner, a cowl that closes against the spinner, and the hub on the drawn thrust line. Before, there was an open gap with a plain pipe in it. The engine sits 1.3 in lower, where the drawing puts the crankshaft.
- Carburettor air duct with ram air gate, side filters and elbow, in the systems layer; the air in it moves at the speed the engine draws it. Holes in it cost ram pressure.
- Landing gear rebuilt from the parts catalogue and the manual: outer cylinder, polished piston, half fork, torque links, ten-spoke wheels, tail wheel fork, pivot castings. It leans forward from a pivot behind the leading edge and folds with one quarter turn.
- Each wheel now stands on a real shock strut: air that is squeezed, oil through a small hole, and the tyre as a spring of its own. At rest the strut is in by 116 mm. The strut, torque links and tyres move with it.
- The landing gear can break: 15 new elements (1,159 in all). It survives touching down at up to about 5 m/s, 4 on one wheel. A broken leg comes off. Shot tyres go flat and drag to their side.
- The inner gear doors are open only while the wheels pass, as the manual says.
- The intro shows the tail structure, control cables, air duct and landing gear. It is made again for each version that changes what it shows.
- The project states that it is not connected with the makers of the real aircraft.

## 0.13.0 (2026-12-30)
- The engine hangs in its real mount: two Y-shaped beams with struts and jury braces, two cross frames, eight rubber bushings in four places, and four bolts at the firewall (manual figure 165, parts catalogue figure 9). It replaces a few plain tubes.
- The mount carries weight, propeller torque and gyroscopic forces: 14 new elements, 1,144 in all. Whole, it gives way at about 14 g. With one strut shot away, about 8 g. A damaged mount lets the engine sag and point aside. If it fails, the engine leaves with the propeller and cowling, and what is left is far too tail-heavy to fly.
- Control cables run from the cockpit to the surfaces with pulleys, cranks and turnbuckles (figures 104, 108, 109, 111, 112). They move with your stick, pedals and trim, and a cut one turns red.
- A cable can only pull. Cutting the left rudder cable kills the left pedal and leaves the right one. The elevator has a double set, so one hit there only costs strength. A trim tab whose cable is cut stays where it was. Losing one aileron cable leaves the other aileron.
- Fuselage frames stand on the stations of the parts catalogue. They were estimates.
- Fixed: when a wing broke off after losing skin, its ribs and spars stayed in the air.
- Discord: the version now shows the GitHub address, and a click on either picture opens it.
- Live clips: the game looks each clip up as a viewer would before showing it, and logs the result. New option "Light clips" for when Discord shows a "?". The clip server keeps clips for an hour instead of 15 minutes, once server/live-card.mjs is pasted again.

## 0.12.0 (2026-12-30)
- The tail is now built like the real one: 338 elements for spars, skins, rivet rows, fabric, tubes and hinges. The aircraft has 1,130 in all, and 17,460 rivets. Ribs stand on the stations of the P-51D parts catalogue. The stress layer (F4) shows them, with elevators and rudder that move.
- Its strength follows a wartime-type measurement: the tailplane of the F-51D yields at 5,570 lb (NACA TN 1719). Ours is unhurt at that load and fails at about 8,050. Before, half a tailplane could bear 14,500 lb.
- A stalled wing shakes the tail with the force NACA measured, so a hard pull into the stall at high speed now puts real load on it.
- Bullets damage the part of the tail they pass through. Elevators and rudder lose their effect when their fabric tears or their hinges go.
- Live clips run on real time. Before, slow motion stopped them almost completely. Slow motion, replays and a halted replay are filmed too, and say so in the picture.

## 0.11.0 (2026-12-29)
- Live clips show the layers of F4: systems, stress and engine, each with its own camera. In Highlights, opening a layer counts as a highlight.
- Continuous clips are now truly continuous. They used to skip everything calm, so a take-off and climb gave no clips. Only a cold aircraft standing still is skipped. The first clip of a flight is 8 seconds, so that it shows sooner.
- A clip no longer gets lost when the window is not drawn for a moment.
- Replays show the layer you had open at each moment, with a green mark on the time bar. Press F4 in the replay to choose one yourself.
- The propeller hub turns in the systems and engine layers. It was filed with the fixed parts.

## 0.10.0 (2026-12-29)
- Take-off: the rudder help no longer fights itself. Above 65 mph it corrected too hard, swung from side to side and could lose the heading altogether. It now holds one heading from standstill until the wheels leave the ground, and your pedals turn that heading. Letting go never makes a jump.
- Tail wheel as in the manual: full rudder turns it 6 degrees (it was 17), and it swings free with the stick well forward. Tyres build their grip up with the angle instead of all at once.
- Toe brakes: left and right pedal each brake their own wheel. With the brake key, the pedals choose the wheel.
- Rudder in flight measured against R&M 2317: 0.67 to 0.82 degrees of rudder for a degree of sideslip, in line with the wartime test. It was 1.1 to 1.3, so the rudder was too weak and the aircraft too stiff.
- With help on, a pull builds up faster: 3.5 g after 0.4 seconds instead of 0.7. The help also recovers from a spin by itself, which the aircraft can now really get into.
- New sound of engine, propeller, guns, hits and explosions, still made from the simulation. Twelve exhaust stubs each with their own place and jet, propeller noise that depends on blade tip speed and on where you stand, the blower at its true pitch, a cockpit that muffles and answers, stereo, and the echo of the ground in a low pass.
- Clouds are no longer drawn finer than the picture under them, and give way first when the graphics card is behind. Live clips drop from 12 to 8 pictures a second while the game runs slowly.
- Live clips are sent one at a time; when the line is slow, the newest replaces the one waiting. The flight log now says how long each clip waited, how long it travelled and how old it is.

## 0.9.0 (2026-12-28)
- Starting the engine as in the wartime manual: battery, fuel, booster pump, priming, ignition, starter, mixture. By one key (I) or by hand on a switch panel (O) that says what comes next. Too little priming, too much, a weak battery or one magneto off all have their real effect.
- New in the menu: Start with a cold engine. The engine can also be stopped, and restarted in the air.
- Electricity: 24 volt battery, 100 amp generator, regulator. Without current there is no high blower gear, no booster pump, no gun sight and no guns, and the radiator door stays where it is.
- The propeller is a real one now: its blades turn between 23 and 65 degrees, moved by a governor on engine oil. Speed can overshoot for a moment, and without oil pressure the blades run to fine pitch.
- Sounds: starter, coughs and first firing, booster pump, hydraulics, wheels locking, tyres on touchdown, switches, wheels-up horn, the howl of a fast Mustang and the snarl of the blade tips. Engine sound changes pitch as an aircraft passes, and arrives later from far away.
- Inside view: generator, starter, battery, switch boxes, booster pumps, horn, radiator door motors, propeller hub and the wiring, with the current moving through it.
- Exhaust smoke while the engine starts. Two new Discord pages: starting the engine, and propeller with generator.

## 0.8.0 (2026-12-28)
- Live clips for Discord. A second small camera films the flight 8 seconds in the past, so it already knows that a kill or manoeuvre is coming. Six kinds of shots: fly-by, orbit, beside, wing, tail, and hunter or hunted in a fight. Speed, height and g are in the picture.
- Discord lab, Live clips: Off, Highlights or Continuous, the address of your clip server, a test button, and an option to keep the last 12 clips on this PC. Nothing is filmed until there is a server or that option is on.
- Clip server for Cloudflare (server/live-card.mjs): keeps a clip for 15 minutes. The first game that sends a clip owns it.
- The camera cuts its own cost back in two steps when the graphics card is slow, and its cost is in the flight log.

## 0.7.2 (2026-12-28)
- Discord lab: a button that shows a 15 second clip from the game as animated WebP, to see whether Discord plays it.
- The intro plays three times in Discord while you are in the menu after the start. Starting a flight ends it at once. Before, it could be cut short with quick Discord updates.

## 0.7.1 (2026-12-28)
- The propeller lever follows the throttle by the book (61 inHg with 3000 rpm, 46 with 2700, 36 with 2400, down to 1800). Before, it stayed at 3000 unless you used [ and ]. Can be turned off, or given its own axis, under Joystick and controls.
- The engine sound follows the load: fuller, sharper and louder with throttle, muffled when throttled back, with crackle in the exhaust at speed.
- Engine speed and manifold pressure on the flight display.
- The logo centres the aircraft by itself at any angle. New app icon: one half structure, one half finished.

## Pictures only (2026-12-27, no new program version)
- New intro: the aircraft is built up from its real elements (airframe, engine, systems, pilot), the skin closes over it, it fires, and the view runs down to one .50 round at true scale. Only the short name is shown.

## 0.7.0 (2026-12-27)
- New name: E.S.D.A.C. AI Research Application, E.S.D.A.C. for short in Discord. Settings, logs and the squadron stay where they were. The program is now ESDAC.exe.
- A moving intro in Discord after the start, made from the aircraft's own model (tools/intro.py). It shows for the first two updates once the project's page on GitHub can be reached.
- Factory drawings (P-51B, North American Aviation, 1942 to 1944) replace estimates. Fuselage, cowl and belly scoop follow the factory's tables: the cowl was right within 0.1 in, the rear fuselage was up to 1.7 in too narrow on each side, the scoop about 3 in, and its mouth is now raked.
- The wing has its 17 real rib stations, spar webs of the real thickness and the counted rivets. Stress is followed in 792 elements (was 540).
- The thrust line points 1 degree 45 minutes down, as on the general arrangement drawing.
- Ailerons follow wartime measurements: stronger at low speed (72 degrees a second at 150 mph, was 59), weaker at high speed as the wing twists and near Mach 0.75.
- The squadron trained on with the new flight behaviour.

## 0.6.1 (2026-12-27)
- Computer pilots no longer dive into the ground. The rule for pulling out of a dive underestimated steep dives and the time to roll upright. In 600 test fights, undamaged crashes went from about 100 to none. LandonGam3r's own training in 0.5.0 brought this to light: that pilot never fired and won by luring others down.
- The squadron trained again under the new rule, with fresh records.
- Live Discord picture: a small server can draw the picture of the moment (server/live-card.mjs). Its address goes into the Discord lab.
- The version is in the presence text too, because Discord may ignore a name sent by a game.

## 0.6.0 (2026-12-27)
- New name: Load Path. Settings and logs stay where they were.
- For the crash after alt-tab: Direct3D 12 is now the usual graphics driver, nothing is drawn while another window is in front of the full screen, and after a crash the next start uses the other driver by itself.
- Joystick buttons and the hat can do every action, under Keys. Old choices are kept.
- Engine, propeller, wheels and flows are shown at their real speed, with the blur a camera would see. Slow motion makes them sharp.
- Learning pilots: a squadron of 24 with names, records and skills of their own. Every dogfight picks them at random, and each decides how hard to fly. They train inside the game; the separate training program is gone.
- Discord: pages about the pilot you fight and the squadron, the version, news without waiting, and pictures from the project's GitHub page, with 216 attitudes drawn in advance.
- The logo is drawn from the model for every version.

## 0.5.0 (2026-12-27)
- Every key and mouse button can be changed under Keys. F1 shows your own keys.
- Slow motion, down to 1000 times slower, with - and =. From 1/30 on, the engine view shows the crank at its true angle, and the engine sound slows down with it.
- Replay with F5: the whole flight again through the same physics, so engine, circuits and stresses are exactly as they were. Pause, jump, drag the bar, or go step by step (1/240 s).
- Discord shows pages of telemetry and names your manoeuvres. The numbers are looked ahead 7.5 seconds. Discord lab in the menu shows the card, a live picture and how good looking ahead is.
- Learning pilots: the computer pilots can train by fighting themselves. The first one (45 minutes, 31,776 fights) beats the written rules at skill 0.45 (72 to 31), is about even at 0.75 (60 to 46), and at full skill is even in wins (52 to 56) but takes far more hits. Written rules stay the usual choice. "Train the enemy pilots.bat" continues the training on your own PC.
- The menu opens a replay of the flight too.

## 0.4.1 (2026-12-27)
- For the crash at start (the graphics card stops responding in the first frames): the graphics cache on disk is no longer used, and screen recorders are kept out of the graphics driver unless you allow them under Settings.
- After a failed start, the next one uses simple graphics by itself. The log says how far a start got, and how long the graphics card and the processor took.
- "Start with Direct3D 12.bat" draws the game in a second way.
- The Discord application ID is built in.

## 0.4.0 (2026-12-27)
- The engine is simulated from the inside: gas pressure and temperature in all 12 cylinders by crank angle. A hit damages the cylinder it strikes; you lose its share of power and hear the missing beat.
- Coolant, aftercooler, oil, fuel, hydraulics and oxygen are real circuits with pumps, valves and pressure. A bullet hole leaks by its size and the pressure behind it. Gauges show the real values.
- Stress in 540 parts of the airframe, down to rivet rows. When one gives way its neighbours take the load, so skin can tear off and wings can fail step by step.
- F4 now has three views: systems, stress and engine. The engine turns in slow motion, and all 12,742 rivets are there.
- A sound wing now breaks at about 9.2 g at combat weight, like real ones in tests. It was 13 g. Flight help and computer pilots stay within 6.5 g.
- Wheels and flaps run on hydraulic pressure and take as long as the pump allows.
- Discord presence, once an application ID is filled in under Settings.
- Fixed: the fin's lift flipped 120 times a second at high speed. This gave false thrust, so drag was tuned again. Top speeds are within 2.4% and climb within 10% of the 1945 test.
- Fixed: trees and clouds were never cut back at low level, whatever the frame rate.
- If the game stops by itself, the next start writes where that happened. The log also shows graphics memory.

## 0.3.0 (2026-12-27)
- The P-51D is rebuilt from the maintenance manual AN 01-60JE-2 (1945): outline, stations, wing, tail, wheels, canopy. The old shape was up to 9 inches off.
- Wing, tail and wheel dimensions in the flight model come from the manual too. The centre of gravity and the line of thrust sit at their own heights.
- 62 internal parts with places, materials and sources (data/p51d_parts.js). Bullets pass through them in order and lose energy in each.
- Fuel tanks seal themselves until shot to pieces. Control cables, guns, ammunition, armour, longerons, hydraulics, gunsight, instruments and oxygen can each fail.
- F4 shows the inside of your aircraft and what is damaged.
- Gun positions and the sight line follow the bore-sighting diagram.
- High and Ultra: removed a shading effect that made dark smears. Trees and clouds are cut back when a lower resolution is not enough.

## 0.2.1 (2026-12-27)
- Fixed: the fuselage and pilot were inside out, so you could look through the aircraft. Every build is now checked for this.
- Fixed: rudder pedals also moved roll and pitch. Each control now follows exactly one axis.
- New: joysticks are read directly from Windows, so sliders and every other axis appear by name. Stick, pedals and throttle are recognised by themselves.
- New controls page with live bars for every axis. Connected devices are written to the flight log.
- Changed settings: joystick axes and buttons are recognised again once; dead zone and softness are kept.

## 0.2.0 (2026-12-26)
- New native Windows version in Godot 4.8 with the flight physics moved to C++.
- Guns, ballistics, damage by section, leaks, fire and structural failure.
- AI pilots flying the same physics, in four skill levels, with friends and up to six enemies.
- 41 km of land with fields, hedges, woods, villages, rivers, sea, an airfield and volumetric clouds.
- P-51D with working cockpit, moving parts, breakable sections and bullet holes.
- Any joystick, several devices at once. Settings, flight log and automatic resolution.
- The browser version stays in the project as the physics reference.

## 0.1.0 (2026-12-25)
- P-51D flight model with 21 automated flight tests against published figures.
- Playable browser version: island, airfield, cockpit, chase and fly-by views, sound.
- Keyboard, mouse, touch and joystick control, optional flight help, autopilot.
- Flight log for test-pilot feedback. Versioned settings with migrations.
