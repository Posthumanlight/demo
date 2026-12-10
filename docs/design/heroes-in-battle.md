# Heroes in battle

**Status:** Agreed, not implemented. The hero's life outside battle (levels, skills, equipment) belongs to
the adventure-map docs.

---

## 1. Role

- Each side may have **one hero**, its commander. A side without a hero fights without one.
- The hero is **not on the grid**: it occupies no cells, can't be targeted by attacks or unit abilities, and
  doesn't count as a unit for "last alliance standing".
- The hero **is in the turn order**: it has a `speed` stat and takes its place in each round's order like a
  unit ([turn-order-and-actions.md](turn-order-and-actions.md) §1).
- The hero's **personal skills can only be used on the hero's own turn**, never during a unit's turn.

---

## 2. What a hero brings

| Contribution | How | Example |
|--------------|-----|---------|
| **Army-wide bonuses** | Passive abilities whose modifiers apply to the hero's units, filtered by tags. | "+2 attack to all friendly [Infantry]", "+1 speed to [Faction_Name] units" |
| **Battle skills** | Active abilities used on the hero's turn, usually paid from an **army resource** such as mana ([abilities.md](abilities.md) §4). | Lightning Bolt, Mass Bless, Rally |
| **Army resources** | Defines and regenerates side-wide pools. | Mana: 20 at start, +5 at the start of the hero's turn |
| **Triggers** | Hero-owned triggers on battle events. | "When a friendly unit dies: +2 mana" |

Hero bonuses are modifiers coming from the hero's passive abilities, not effects. They can't be dispelled,
and they end if the hero retreats (the hero's units have left too).

---

## 3. The hero's turn

1. Start of turn: cooldowns of hero skills count down; army resources with "on hero turn" regeneration
   regenerate; `turn_started` triggers fire.
2. The hero may use skills, subject to their costs and limits (typically `per_turn 1`, HOMM3-like:
   one spell per turn; set per skill in data).
3. The hero may **order a retreat** for its side ([objectives-and-victory.md](objectives-and-victory.md) §4).
4. End turn.

The hero has no movement and no action economy of its own: what it can do in a turn is limited only by
its skills' costs and limits. **Proposed.**

---

## 4. Targeting from off the grid

- Hero skills **ignore range**: they can target any cell or unit on the board.
- **Proposed:** hero skills ignore line of sight.
- Target filters and area filters apply as usual (e.g. "one hostile unit", "all friendly [Human] units").

---

## 5. Hero stats and tags

- Heroes have stats from the same stat system ([units-and-stats.md](units-and-stats.md)); in battle only some
  matter: `speed`, plus stats their skills read (e.g. `spell_power` scaling Lightning Bolt damage).
- Heroes have tags (e.g. their faction), so skills and auras can say "only for units of the hero's faction".
- Heroes have no `hp` in battle and can't die there; losing the battle has consequences on the adventure map.

---

## 6. Open questions

- If a side has no hero, can it still retreat? (Proposed: yes, as a special action on any of its units' turns.)
- Should hero skills have an action limit per turn shared across all skills (e.g. one skill per turn total)
  or only per-skill limits (proposed)?
- Should heroes ignore line of sight (proposed) or need LOS from some friendly unit?
- Can an enemy affect a hero at all (e.g. drain its mana)? Proposed: only through army-resource operations.
