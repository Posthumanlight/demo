# Design docs

Game-design specifications for Metawars, one file per feature.

| Doc | Feature | Status |
|-----|---------|--------|
| [combat-map.md](combat-map.md) | Tactical battle grid, terrain, units on the grid, movement | Implemented (ZoC rule: Future) |

## Conventions

- **Design docs describe rules and intent. `CLAUDE.md` describes code architecture.** If a question is
  "what should happen in the game?", the answer belongs here; "how is the code organised?" belongs in CLAUDE.md.
- Status markers: **Draft** (under discussion), **Agreed** (approved, may not be built yet),
  **Implemented** (built and covered by tests). Individual sections may carry their own status
  (e.g. a rule that is designed but not yet active is marked *Future*).
- When a game rule changes, update the doc **in the same change** as the code and tests.
- Every rule marked Agreed/Implemented should have a matching automated test in `godot_files/tests/`.
- Use ASCII diagrams for grid examples. Legend used across docs:
  `.` open, `,` rough, `~` water, `w` low wall, `W` high wall, letters/digits in examples = units.
