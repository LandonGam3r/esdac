# ADR 1: our own section-based physics and renderer, no libraries

**Context.** Damage must change flight naturally, and updates must not break the game. JSBSim uses whole-aircraft tables, which do not know about a missing wing tip.
**Decision.** Write the physics from separate sections, and draw with plain WebGL 2.
**Consequences.** Nothing external can break in this version, and damage comes almost free. We carry the burden of proof, so every change must pass the flight tests. A comparison with JSBSim is still worth doing.
