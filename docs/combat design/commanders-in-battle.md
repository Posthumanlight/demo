# Commanders in battle

**Status:** Implemented: the role (§1), battle skills (§2, §3), stats (§5), the Tactics Points pool (§6), the
commander's own passives (§7) and its place in the turn order. *Future*: army-wide bonuses, retreat, triggers,
TP regeneration (§2, §3, §6). The commander's life outside battle (levels, skills, equipment) belongs to the adventure-map docs.

---

## 1. Role

- Each side may have **one commander**. A side without a commander fights without one.
- The commander is **not on the grid**: it occupies no cells, can't be targeted by attacks or unit abilities,
  and doesn't count as a unit for "last alliance standing" or any other victory condition.
- The commander **is in the turn order**: it has a `speed` stat and takes its place in each round's order like
  a unit ([turn-order-and-actions.md](turn-order-and-actions.md) §1).
- On its turn the commander uses **skills** (§2, §3) or ends the turn. Skills can only be used on the
  commander's own turn, never during a unit's turn.
- **The commander leaves the battle when its side has no living unit.** From then on it is skipped in the turn
  order like a dead stack. A side that has a commander but no units at the start is out from the start.

---

## 2. What a commander brings

| Contribution | How | Example |
|--------------|-----|---------|
| **Army-wide bonuses** (*Future*) | Passive abilities whose modifiers apply to the commander's units, filtered by tags. | "+2 attack to all friendly [Infantry]", "+1 speed to [Faction_Name] units" |
| **Battle skills** | Active abilities used on the commander's turn, usually paid from an **army resource** such as Tactics Points ([abilities.md](abilities.md) §4). Implemented: Rally, Strike, Bombard, Resurrect ([abilities.md](abilities.md) §3.2). | Rally: a friendly unit takes an extra turn |
| **Army resources** | Defines the side-wide pools. Today: Tactics Points (§6). | TP: starts full, capped by the commander's `max_tactics_points` |
| **Triggers** (*Future*) | Commander-owned triggers on battle events. | "When a friendly unit dies: +2 TP" |

Commander bonuses are modifiers coming from the commander's passive abilities, not effects. They can't be
dispelled, and *Future*: they end if the commander retreats (the commander's units have left too). Today a commander's
passives modify only **the commander's own stats** (§7).

---

## 3. The commander's turn

1. Start of turn: the start steps run (the same ones as for units: `turn_started` triggers fire; cooldowns of
   skills count down).
2. The commander uses skills, as many as its actions and the skills' costs allow.
3. End turn: the turn ends when a skill with `ends_turn` resolves, or when the player ends it (also with actions left or none).

- The commander has the `actions_per_turn` stat (default 1), like units
  ([turn-order-and-actions.md](turn-order-and-actions.md) §3). A skill that `consumes_action` uses one; a
  **free** skill (e.g. Strike) uses none. So with the default of 1, a commander uses one action skill per turn
  plus any number of free skills, while TP lasts. A passive can raise `actions_per_turn`.
- A skill can also `ends_turn` (Resurrect does).
- The commander has no movement. *Future:* it may **order a retreat** for its side
  ([objectives-and-victory.md](objectives-and-victory.md) §4).

---

## 4. Targeting from off the grid

- Commander skills **ignore range**: they can target any cell or unit on the board.
- Commander skills **ignore line of sight** (confirmed): they need no friendly unit to see the target.
  The shape of an area skill still applies in full (e.g. Bombard's 2×2 square).
- Target filters and area filters apply as usual (e.g. "one hostile unit", "all friendly [Human] units").

---

## 5. Stats and tags

- Commanders have their own stat catalog, separate from the units' one, but with the same modifier system
  ([units-and-stats.md](units-and-stats.md)). The stats:

  | Stat | Default | Meaning |
  |------|---------|---------|
  | `attack` | 0 | No effect on its own: read only by abilities and passives (e.g. to scale a skill). |
  | `defence` | 0 | Same: read only by abilities and passives. |
  | `magic` | 0 | Same: read only by abilities and passives (e.g. scaling Lightning Bolt damage). |
  | `max_tactics_points` | 0 | Maximum of the side's Tactics Points pool (§6). |
  | `actions_per_turn` | 1 | Actions the commander has each turn (0..10), as for units. |
  | `speed` | 0 | Place in the turn order, 0..100, same meaning as the unit stat. |

- A stat from the unit catalog can't be used on a commander, and the other way round (e.g. a commander has no
  `hp`): data that does so is rejected when it is loaded.
- Commanders have no `hp` in battle and can't die there; losing the battle has consequences on the
  adventure map.
- Commanders have tags from the shared tag catalog ([tags.md](tags.md)) (e.g. their faction), so skills and
  auras can say "only for units of the commander's faction".

---

## 6. Tactics Points

- **Tactics Points (TP)** are a **side-wide army resource** ([abilities.md](abilities.md) §4), pool id
  `tactics_points`. It is not the units' `energy`: every stack keeps its own per-stack `energy` pool
  ([units-and-stats.md](units-and-stats.md)), unrelated to TP.
- The maximum is the commander's `max_tactics_points` stat, so a passive can raise it.
- It **starts full**. Skills spend it ([abilities.md](abilities.md) §4, `army_resource` cost). There is
  **still no regeneration**; it will come as a pool regeneration stat, refilled at the start of the
  commander's turn. *Future.*
- **A side without a commander has no TP.**
- Any ability of the side may spend it; commanders' skills do. A skill whose cost the pool can't cover is rejected.

---

## 7. Data

- One file per commander type: `data/commanders/<id>.tres`. Like unit types, a commander may name a `parent`
  and list only the differences (the same rules as [units-and-stats.md](units-and-stats.md) §4.1, minus
  movement and size).
- Visual data (portrait, model) is kept apart from the rules data.
- A commander lists **passive abilities** ([abilities.md](abilities.md) §7.1); their modifiers change the
  commander's own stats (e.g. +10 `max_tactics_points`, +5 `speed`).

---

## 8. Open questions

(Settled: the per-turn limit is `actions_per_turn` plus free skills (§3); commanders ignore line of sight (§4).)

- If a side has no commander, can it still retreat? (Proposed: yes, as a special action on any of its units' turns.)
- Can an enemy affect a commander at all (e.g. drain its TP)? Proposed: only through army-resource operations.
