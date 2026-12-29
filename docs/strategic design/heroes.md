# Heroes

**Status:** Draft. The definition, movement and start (§2–§4) are implemented (M19). Hiring, levels, talents, defeat and equipment
(§5) are **Planned**. Items marked **Proposed** are listed under *Open questions*.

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
- Talents, items and unit types will change the number and the terrain costs as stat modifiers.

---

## 4. The start of a match

Every player starts with one hero at the entrance of the start region's first city, or of its first control node if it has no
city. That city or control node belongs to the player. Which heroes and which resources players start with is in
`data/adventure/match_start.tres`; choosing them comes with [victory-and-match-setup.md](victory-and-match-setup.md).

---

## 5. Planned

Hiring and the three hero slots, experience and levels, talents ([hero-talents.md](hero-talents.md)), what happens to a defeated
hero, artifacts and equipment, the army's stacks ([armies.md](armies.md)).

---

## 6. Open questions

- 60 movement points for everybody (§3)? Differences between heroes are possible today, by data alone.
- May two players lead the same hero? (Today: yes, when a map has more players than there are heroes.)
