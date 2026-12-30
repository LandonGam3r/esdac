# Inside the P-51D: engine, fluids, metal (since 0.4.0)

| Part | File | What it follows |
|---|---|---|
| Engine | native/core/merlin.hpp | Gas in 12 cylinders by crank angle (steps of 4 degrees): valves, burning, heat to the walls, leaks |
| Fluids | native/core/plant.hpp | Coolant, aftercooler, oil, fuel, hydraulics, oxygen, air through both blower stages |
| Metal | native/core/airframe.hpp | 1,159 elements: spar caps, webs, skin strips, longerons, rivet rows. 120 times a second |
| Starting, electricity, governor | native/core/start.hpp | Firing beat by beat until the engine runs; battery, generator and loads; blade angle from oil pressure and speed (0.9.0) |
| Picture | tools/models/p51_inside.py, game/scripts/inside.gd | Moving engine, pipes, tanks, ribs, stringers, 18,244 rivets. F4 |

The crank-by-crank engine runs only for the player. Other aircraft average the state of the same 12 cylinders. Everything else is the same for all.
Flight power still comes from the published power curves; the gas model decides what share is left when something is broken. At full power they agree within 2% at low level and 9% at 25,000 ft; at low cruise power the gas model gives 11% less.

## Checked against
| What | Model | Real | Source |
|---|---|---|---|
| Power at 3,000 rpm, 61 inHg | 1,487 hp | 1,490 hp | rating |
| Power at 3,000 rpm, 67 inHg | 1,635 hp | 1,690 hp | NACA cooling test of the V-1650-7 |
| Coolant flow at 3,000 rpm | 209 gal/min | 209 gal/min | same test, used as input |
| Oil, fuel, hydraulic pressure | 75, 17, 825-1,050 lb/sq in | 70-80, 16-18, 800-1,100 | manual, PDF p.183, 251, 296 |
| Load that breaks a sound wing | 89,792 lb | 89,600 lb | NACA TM 1397, 72 P-51D wings. One constant is tuned to this |

| Blade stops | 23 and 65 degrees | the same | manual, PDF p.189, 195 |
| Standing still at 30 inHg, fine pitch | 2,329 rpm | 2,300 rpm, usual magneto check | manual p.183 checks at 2,300 |
| One magneto off | 83 rpm less | 100 to 130 at most | manual p.183 |
| Booster pump, primer | 12 lb/sq in; 3.5 s cold | 12 to 14; 3 to 4 s cold, 1 s hot | manual p.76, 333 |
| Generator | 28.2 V, 100 A at most | 27.5 to 28.5 V, 100 A | manual p.339, 341 |
| Wheels-up horn | below 22.8 inHg | 22 inHg | manual p.325 |

## Estimates
Since 0.9.0 also: inner resistance of the battery, starter pull (900 Nm at the crank), engine speed at which the generator comes in (1,150 rpm), chance of each firing, loads of single units, the curve of propeller power against blade angle, and the exact places of electrical units within the compartment the manual names.
Connecting rod length, valve flow areas, combustion share (0.90), spar caps, wing skin inboard of station 135, rivet spacing along the ribs, longeron and fuselage skin sizes, bearing wear, hydraulic cylinder volumes, accumulator size, pipe routes, outer shapes of engine castings. These are what further factory drawings should replace. Ribs, spar webs and the rivets along the spars are from the drawings since 0.7.0.

Since 0.13.0 also: depth and width of the mount beams, its strength (12 g with full power and a hard turn at once), the mass that hangs on it (1,100 kg), heights and widths of the cable routes, crank radii, and that the elevator's "dual set" means two cables each way.

Since 0.14.0 also: lengths, diameters and strength of the landing gear, its air spring and oil hole, tyre stiffness, the place of the pivot, and the duct behind the drawn mouth.

## Not simulated yet
Stretch of the control cables, the elevator bobweight, fatigue, propeller damage, tank sloshing.

## Drawings
LandonGam3r reports (2026-12-27) that permission was given to use the drawings. None have been received here yet. Keep the written permission next to the project and check what it covers: use in the program, publishing the game, and sharing the drawings themselves are three different things. The drawings themselves stay out of this repository.

Update, later on 2026-12-27: getting the drawings turned out to cost a monthly membership. Not bought. Other sources are in docs/04-p51-sources.md.
