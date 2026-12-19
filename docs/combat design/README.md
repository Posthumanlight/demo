# Design docs

Game-design specifications for Metawars, one file per feature.

### Combat (start with [combat-overview.md](combat-overview.md))

| Doc | Feature | Status |
|-----|---------|--------|
| [combat-overview.md](combat-overview.md) | Battle flow, glossary, map of the combat docs | Agreed |
| [combat-map.md](combat-map.md) | Tactical battle grid, terrain, units on the grid, movement | Implemented (ZoC rule: Future) |
| [units-and-stats.md](units-and-stats.md) | Stacks, open stat system, stat modifiers, unit families (base + upgrades, folder layout) | Implemented (conditions: Future) |
| [tags.md](tags.md) | Tags, tags granting tags, tag queries | Implemented (effect/terrain tags: Future) |
| [conditions-and-events.md](conditions-and-events.md) | Conditions, battle events, trigger resolution order | Implemented (tags condition, queue, damage hooks, per-battle trigger rules, ability and objective events; other conditions, reactions: Future) |
| [turn-order-and-actions.md](turn-order-and-actions.md) | Rounds, speed order, move + `actions_per_turn` actions (default 1) | Implemented (incl. death of the active actor, commanders in the order, `actions_per_turn`, extra turns, cooldowns; effects, stun skips: Future) |
| [attacks-and-damage.md](attacks-and-damage.md) | Range, line of sight, damage formula, crits, death | Implemented (incl. move-then-attack as one order, ability damage, area damage, binary line of sight with forest and tags) |
| [effects.md](effects.md) | Buffs and debuffs: duration, stacking, restrictions, dispels | Agreed |
| [abilities.md](abilities.md) | Active, passive, trigger, aura and reaction abilities; costs; operations | Passive and active abilities implemented (targeting, pool and cooldown costs, turn flags, `deal_damage`, `resurrect`, `grant_extra_turn`); charges, triggers, auras, reactions: Future |
| [commanders-in-battle.md](commanders-in-battle.md) | Off-grid commander in the turn order, stats, Tactics Points, passives, skills, army bonuses | Implemented (core, stats, TP, own passives, battle skills; army bonuses, TP regeneration: Future) |
| [objectives-and-victory.md](objectives-and-victory.md) | Victory points, objectives, points of interest, battle end | Last alliance standing implemented; rest Future |
| [deployment.md](deployment.md) | Turn 0: each side rearranges its units in its deploy zone, then Ready | Implemented for hot-seat play (server hiding, AI: Future) |
| [procedural-battle-maps.md](procedural-battle-maps.md) | Random battle map generator: presets, symmetry, measure and repair, deploy zones | Implemented for 1v1 (*open*, *chokepoints*, *flanks*, plains); other presets and layouts: Future |

### Presentation

| Doc | Feature | Status |
|-----|---------|--------|
| [camera.md](camera.md) | Camera zoom and pan: controls (touch, wheel, keys), zoom curve, bounds | Implemented for the battle screen (rotation, adventure-map camera: Future) |
| [vfx.md](vfx.md) | Visual effects: launch / travel / impact pieces, unit and ability effects, defaults, Android budget | Implemented for attacks and abilities (arc trajectory, hit/death effects, quality setting: Future) |
| [combat-ui.md](combat-ui.md) | Battle screen UI: highlights, grid, ground/apron, debug toggle, tooltips, turn feed | Implemented |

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
