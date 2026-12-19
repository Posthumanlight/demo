# Combat overview

**Status:** Agreed, not implemented. Items marked **Proposed** are defaults chosen while writing the spec;
they are listed under *Open questions* in the doc that owns them.

This is the entry point to the combat design. It describes how a battle flows from start to finish and
which document owns which rule.

---

## 1. The combat docs

| Doc | Owns |
|-----|------|
| [combat-map.md](combat-map.md) | The grid, terrain, footprints, movement rules, zone of control. *Implemented.* |
| [units-and-stats.md](units-and-stats.md) | Stacks (count × creatures), the open stat system, stat modifiers. |
| [tags.md](tags.md) | Tags on units, abilities, effects and terrain; tags granting other tags; tag queries. |
| [conditions-and-events.md](conditions-and-events.md) | The shared rules vocabulary: conditions, battle events, trigger resolution order. |
| [turn-order-and-actions.md](turn-order-and-actions.md) | Rounds, speed order, what a unit may do in its turn. |
| [attacks-and-damage.md](attacks-and-damage.md) | Melee and ranged attacks, range, line of sight, the damage formula, crits, deaths. |
| [effects.md](effects.md) | Buffs and debuffs: durations, stacking, dispels, immunities. |
| [abilities.md](abilities.md) | Active, passive, triggered, aura and reaction abilities; targeting; costs; operations. |
| [commanders-in-battle.md](commanders-in-battle.md) | The off-grid commander: its turn, stats, Tactics Points, its skills, its army-wide bonuses. |
| [objectives-and-victory.md](objectives-and-victory.md) | Victory points, objective sites, primary and secondary objectives, how a battle ends. |

---

## 2. Design pillars

1. **Everything is data.** Stats, tags, effects, abilities and objectives are definitions (`.tres`), not code.
   New content should almost never need new code; new *kinds* of rules are added as new building blocks
   (a new condition, operation or cost type) that every definition can then use.
2. **One vocabulary, used everywhere.** The same tag queries and conditions select attack bonuses, ability
   targets, aura recipients, dispels, immunities, trigger filters and objective requirements.
3. **Deterministic.** Integer math only, one seeded random generator per battle, fixed resolution orders.
   The server, every client and every replay compute the same result (see CLAUDE.md, *Determinism*).
4. **Readable outcomes.** Damage is deterministic except for critical hits, so the UI can always preview
   "kills 3–5 creatures" before the player commits.

---

## 3. Glossary

| Term | Meaning |
|------|---------|
| **Side** | One player's (or AI's) army in the battle. |
| **Alliance** | A group of mutually friendly sides. A side with no allies is an alliance of one. Victory is per alliance. |
| **Unit** | One token on the grid: a **stack** of `count` identical creatures ([units-and-stats.md](units-and-stats.md)). |
| **Commander** | A side's commander. Not on the grid, but has a slot in the turn order ([commanders-in-battle.md](commanders-in-battle.md)). |
| **Actor** | Anything that takes turns: units and commanders. |
| **Round** | Every actor acts once, fastest first. |
| **Turn** / **activation** | One actor's go within a round. |
| **Ability** | Anything a unit or commander can do or has: attacks, skills, passives, auras, reactions. |
| **Effect** | A buff or debuff attached to a unit, with a duration and stacking rule. |
| **Operation** | A building block an ability or trigger performs: deal damage, heal, apply an effect, move a unit… |
| **Condition** | A yes/no test used to filter targets, gate bonuses, fire triggers, score objectives. |
| **VP** | Victory points, scored by sides through their objectives; an alliance's total is the sum of its sides'. |
| **Objective site** | A marked tile; a side captures it by ending a move on it and keeps it until another side captures it. |
| **Primary / secondary** | A side's one primary objective (chosen for the army) and its hand of random secondary missions. |

---

## 4. Battle flow

```
Turn 0 (only with deploy zones; deployment.md)
  └─ each side in turn rearranges its units inside its zone, then Ready
Battle start
   ├─ Get a notification of battle mode (Destruction (destroy all enemy units) or Conquest (using Victory Points)
  ├─ place armies (scenario deployment), apply battle-start passives and commander bonuses
  ├─ capture the sites under starting units, deal each side's secondary missions
  ├─ fire BattleStarted triggers
  └─ Round 1
Round N
  ├─ build the turn order: all living actors sorted by speed (turn-order-and-actions.md)
  ├─ fire RoundStarted triggers
  ├─ for each actor in order (skipping those that died or left):
  │    ├─ Start of turn: effect durations, cooldowns, energy, start-of-turn triggers
  │    ├─ The actor's owner submits orders (move, actions, abilities) — or the AI does
  │    ├─ Each order resolves immediately, producing events; triggers and reactions fire
  │    ├─ End of turn: end-of-turn triggers
  │    └─ Check instant victory (last alliance standing, VP cap); captures and kills score at once
  ├─ End of round: announce RoundEnded, score objectives (owned sites), refresh secondary missions
  │    (RoundEnded triggers run after the scoring; turn-order-and-actions.md §5)
  └─ Check victory (last alliance standing, VP cap, round limit) → next round or battle end
Battle end
  └─ results: winner (or draw), surviving stack counts, retreated armies → adventure map
```

Each turn is one asynchronous step: the server stores the state, notifies the owner of the next actor,
and waits for their orders. AI actors act immediately on the server.

---

## 5. What a battle needs as input

- A **battle scenario**: the map, deployment zones or placements, objectives and their VP, the VP cap and the
  round limit ([objectives-and-victory.md](objectives-and-victory.md)).
- For each side: its **commander** (optional), its **stacks** (unit type + count), and alliance membership.
- A **seed** for the battle's random generator (critical hits, any other random rule).

## 6. What a battle produces

- The ordered log of accepted orders and the resulting events (replays, network).
- The outcome: winning alliance or draw, how it ended (annihilation, VP cap, round limit, retreat).
- Per side: surviving stacks with their counts, whether the commander retreated. The adventure-map rules decide
  what happens next (experience, captured objectives, etc.).

