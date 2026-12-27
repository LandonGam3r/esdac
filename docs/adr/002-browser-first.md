# ADR 2: browser first, Godot at milestone 5

**Context.** Handling needs many quick test flights.
**Decision.** Plain scripts that open from a folder or a web page, with no build step.
**Consequences.** A new version is one refresh away. The app/ folder will be replaced in Godot. core/ and data/ will be reused or translated, with the same flight tests as proof.
