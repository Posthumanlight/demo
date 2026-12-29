# Heroes

**Status:** Draft. The definition, movement and start (§2–§3, §6) are implemented (M19), map stats, experience and levels (§4–§5) too
(M20). Hiring heroes, defeat and equipment (§7) are **Planned**. Items marked **Proposed** are listed under *Open questions*.

A hero is a player's character on the adventure map. It leads an army and is that army's commander in battle.

---

## 1. Role

- Only heroes move on the map. An army without a hero is a garrison and stays where it is.
- A player starts with one hero and can never have more than three ([strategic-overview.md](strategic-overview.md) §2).
- In battle the hero is the **commander** of its side
  ([commanders-in-battle.md](<../combat design/commanders-in-battle.md>)).

---

## 2. Definition

One file per hero, `data/adventure/heroes/<id>.tres`:

| Field | Meaning |
|-------|---------|
| `id`, `display_name` | Identity and player text. |
| `faction` | The faction's id, as in the unit folders (e.g. `f0_empire`). |
| `commander` | The commander file that describes the hero in battle: stats, skills, passives. |
| `movement` | Movement points per day (§3). |

The map side and the battle side are separate files on purpose: a battle number is never copied into the hero file. Several
heroes may name the same commander.

The model and the portrait are client data, `client/adventure/heroes/visuals/<id>.tres`.

**Placeholders until there are real heroes:** Aurelia, Cassian, Theodora, Leontius; Field Commander and Tactician in battle; the
Magi Synesis model.

---

## 3. Movement points

- Every hero has **60** movement points per day. **Proposed.** Measured on generated maps: a neighbouring control node costs
  35–55 on average, the nearest crossing 41–86, the enemy city 179–303. A node or a crossing takes about a day, the enemy three
  to five days.
- They are full again every morning; what is left at day end is lost. Beating a guard costs none; meeting another player's army
  ends the hero's day ([map-turns-and-orders.md](map-turns-and-orders.md) §4.2).
- What a step costs is in [adventure-map.md](adventure-map.md) §6, how a hero walks in
  [map-turns-and-orders.md](map-turns-and-orders.md) §4.
- Talents change the number (§4). Items and unit types will change it and the terrain costs in the same way.

---

## 4. Map stats

What a hero is good at outside battle. They are stats like those of units and commanders
([units-and-stats.md](<../combat design/units-and-stats.md>)): a base value changed by modifiers. Their catalog is
`data/stats/hero_stat_catalog.tres`.

| Stat | Base | Range | Meaning |
|------|------|-------|---------|
| `movement` | from the hero's file | 1 and more | Movement points per day |
| `experience_pct` | 0 | 0 and more | This many percent more experience |
| `trade_pct` | 0 | 0–50 | Points added to the share the market gives ([resources-and-economy.md](resources-and-economy.md) §3) |
| `hire_discount_pct` | 0 | 0–90 | Percent off the price of mercenaries ([armies.md](armies.md) §2) |

---

## 5. Experience and levels

- A hero gains experience from **chests** (500, instead of the gold), **training grounds** (500, once per hero) and **beaten
  guards** (as much as the guard's strength, 130 to 1000).
- It starts at level 1. The experience needed for each further level, counted from the start:

| Level | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|
| Experience | 1000 | 2000 | 3200 | 4600 | 6200 | 8000 | 10000 |

| Level | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|
| Experience | 12200 | 14700 | 17500 | 20600 | 24300 | 28700 | 34000 |

- Level 15 is the last one. The table is in `data/adventure/hero_growth.tres`.
- Every level above the first gives one talent ([hero-talents.md](hero-talents.md)).
- Guards are still beaten automatically, so experience is easy to get until battles are connected.

---

## 6. The start of a match

Every player starts with one hero at the entrance of the start region's first city, or of its first control node if it has no
city. That city or control node belongs to the player. Which heroes and which resources players start with is in
`data/adventure/match_start.tres`; choosing them comes with [victory-and-match-setup.md](victory-and-match-setup.md).

---

## 7. Planned

Hiring heroes and the three hero slots, what happens to a defeated hero, artifacts and equipment. Its army is in
[armies.md](armies.md).

---

## 8. Open questions

- 60 movement points for everybody (§3)? Differences between heroes are possible today, by data alone.
- May two players lead the same hero? (Today: yes, when a map has more players than there are heroes.)
