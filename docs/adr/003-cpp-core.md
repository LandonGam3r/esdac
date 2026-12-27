# 003 The C++ core becomes the master
**Context.** Dogfights need many aircraft at 240 steps a second, which GDScript and JavaScript inside Godot cannot give.
**Decision.** Port the physics to header-only C++17 without engine code, generated from the same data file, and test it against the JavaScript version.
**Consequences.** The core can move to another engine or run the robot-player training without graphics. A compiler is needed to change it.
