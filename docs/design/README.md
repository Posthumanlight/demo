# Design docs

Game-design specifications for Metawars, one file per feature.

### Combat (start with [combat-overview.md](combat-overview.md))

| Doc | Feature | Status |
|-----|---------|--------|
| [combat-overview.md](combat-overview.md) | Battle flow, glossary, map of the combat docs | Agreed |
| [combat-map.md](combat-map.md) | Tactical battle grid, terrain, units on the grid, movement | Implemented (ZoC rule: Future) |
| [units-and-stats.md](units-and-stats.md) | Stacks, open stat system, stat modifiers | Implemented (conditions: Future) |
| [tags.md](tags.md) | Tags, tags granting tags, tag queries | Implemented (effect/terrain tags: Future) |
| [conditions-and-events.md](conditions-and-events.md) | Conditions, battle events, trigger resolution order | Implemented (tags condition, queue, damage hooks; other conditions, reactions: Future) |
| [turn-order-and-actions.md](turn-order-and-actions.md) | Rounds, speed order, move + one action | Implemented (heroes, effects, cooldowns: Future) |
| [attacks-and-damage.md](attacks-and-damage.md) | Range, line of sight, damage formula, crits, death | Implemented (area damage: Future) |
| [effects.md](effects.md) | Buffs and debuffs: duration, stacking, restrictions, dispels | Agreed |
| [abilities.md](abilities.md) | Active, passive, trigger, aura and reaction abilities; costs; operations | Passive abilities implemented; rest Future |
| [heroes-in-battle.md](heroes-in-battle.md) | Off-grid hero in the turn order, skills, army bonuses | Agreed |
| [objectives-and-victory.md](objectives-and-victory.md) | Victory points, objectives, points of interest, battle end | Last alliance standing implemented; rest Future |

Decisions marked **Proposed** inside a doc are defaults chosen while writing; each is listed in that doc's
*Open questions* until confirmed.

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
