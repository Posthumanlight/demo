# Items and map sites

**Status:** Draft. Items marked **Proposed** are listed under *Open questions*. The object definitions (§2–§5) are
implemented as data (`data/adventure/objects/`). In a match heroes take pickups and claim sites, claimed sites pay income (M19), and
markets, mercenary camps, chests and training grounds work (M20); §4 says what doesn't yet. Artifacts (§7) are **Planned**.

This doc owns everything that sits on adventure-map tiles: nodes as objects, resource sites, buildings, pickups and
the data of neutral guards. Where they are placed is in [adventure-map.md](adventure-map.md) §5 and
[strategic-map-generation.md](strategic-map-generation.md); how visits happen during the day is in
[map-turns-and-orders.md](map-turns-and-orders.md) §4.4.

---

## 1. Categories

| Category | Examples | Solid? | Who benefits |
|----------|----------|--------|--------------|
| **City**, **control node** | One per territory | Yes | The node's owner ([control-nodes-and-cities.md](control-nodes-and-cities.md)) |
| **Resource site** | Gold mine, farm | Yes | Its owner, every day (§3) |
| **Building** | Watchtower, market | Yes | Its owner (passive effects) or the visitor (visit effects) |
| **Pickup** | Resource pile, treasure chest | No | The first army to step on it; then it disappears |

Neutral guards are not objects: they are stationary armies (§5).

**Dwellings (*Planned*).** Units are hired on the map only at a mercenary camp ([armies.md](armies.md) §2). Every other dwelling is a
building one claims like a resource site: it adds growth to its owner's **nearest city**, of two equally near ones to that with the
lower id. Dwellings come with recruiting in cities ([buildings.md](buildings.md)).

---

## 2. What an object is made of

Every object type is one data file built from the same blocks. A new object needs no code; a new *kind* of effect is
one small class.

| Field | Meaning |
|-------|---------|
| `id`, `display_name`, `description` | Identity and player text. |
| `category` | §1. |
| `size` | Footprint in tiles, anchored at its top-left tile. Solid objects block their footprint. |
| `entrance` | The **visit tile**, as an offset from the anchor. Next to the footprint for solid objects; the tile itself for pickups. |
| `value` | How much it is worth to a player. Balances maps and sets guard strength (§5). |
| `claim_cost` | Price of claiming it without an army (§3). |
| `passive` | Effects that work for the owner all the time (§4). |
| `on_visit` | Effects that fire when an army enters the visit tile (§4). |
| `visit_limit` | `always`, `once per hero` (later visits only open its window), or `consumed` (it disappears). |

---

## 3. Claiming resource sites

A resource site has its own owner, separate from the owner of the territory's node. A player claims an unowned or
hostile site in one of two ways:

1. **With an army:** the army enters the site's visit tile. Free, and possible in any territory.
2. **Without an army:** the player pays the site's `claim_cost` (gold and manpower) with an economy order
   ([map-turns-and-orders.md](map-turns-and-orders.md) §4.4; not implemented). This needs both:
   - the player owns the territory's node, and
   - no living neutral guard protects the site.

Buildings with passive effects follow the same rule. **Proposed.** Objects without passive effects have no owner.

**Example.** You take a control node whose territory holds a guarded gold mine and an unguarded farm. You can have
the farm claimed for 400 gold and 5 manpower. The mine needs a hero: beat the guard, then either step
on its visit tile or pay 1000 gold and 20 manpower.

---

## 4. Effects

| Effect | Slot | Meaning |
|--------|------|---------|
| Daily income | passive | The owner gains an amount of one resource at day end. |
| Income bonus | passive | The owner's resource sites in the same territory give a percentage more. |
| Vision | passive | The owner sees armies within a radius ([fog-of-war.md](fog-of-war.md)). |
| Grant resource | visit | The visitor gains an amount of one resource. |
| Grant experience | visit | The visiting hero gains experience ([heroes.md](heroes.md) §5). |
| Open screen | visit | A window opens (city, control node…). |
| Trade | visit | Opens the market: resources for resources ([resources-and-economy.md](resources-and-economy.md) §3). |
| Hire | visit | Opens the camp: units for gold ([armies.md](armies.md) §2). |
| Choice | visit | A window offers several visit effects; the player takes **one**, and the object is used up only then. |

A passive effect can't be put in the visit slot or the other way round.

**When they work:**

| Thing | A hero passes over its visit tile | A hero ends its walk there |
|---|---|---|
| Resource pile | taken | taken |
| Treasure chest | nothing, it stays | its window opens: 1000 gold or 500 experience |
| Training ground | 500 experience, once per hero | the same, and its window opens |
| Resource site, watchtower, storehouse of somebody else or nobody | becomes the player's | becomes the player's |
| Market, mercenary camp | nothing | its window opens |
| City, control node | nothing | its window opens (a placeholder) |

- What a hero picks up can be spent at once.
- **A chest waits for the choice.** Closed without one, it stays where it is, also for others. The window can be opened again while
  the hero stands there.
- **What a place offers is ordered while the hero stands at its visit tile.** That costs no movement, and works as often as one likes.
- **Income** is paid at day end, per site: `amount × (100 + bonuses) / 100`, rounded down. The bonuses are the income bonuses of
  the same owner in the same territory.
- **Not implemented:** claiming without an army, vision, what the windows of cities and control nodes are for.

---

## 5. Neutral guards

| Field | Meaning |
|-------|---------|
| Tile | Where it stands. Contact is on adjacent tiles only ([map-turns-and-orders.md](map-turns-and-orders.md) §4.3). |
| Strength | A number. Which units it makes is in [neutrals.md](neutrals.md) §3. |
| Stacks | Optional: an exact army of up to 7 stacks (unit type and count), for hand-made maps. It overrides the strength. |
| Guards | The object it protects, or the crossing it stands in. |

---

## 6. The objects

Resources: gold, metals, materials, food, manpower. What they are worth is in
[resources-and-economy.md](resources-and-economy.md) §2. All amounts are placeholders. `Entrance` is the offset from the top-left tile.

| Object | Category | Size | Entrance | Value | Claim cost | Effect |
|--------|----------|------|----------|-------|------------|--------|
| City | city | 5×5 | (2, 5) | 0 | – | Opens the city screen |
| Control node | control node | 2×2 | (0, 2) | 0 | – | Opens the node screen |
| Gold mine | site | 2×1 | (1, 1) | 1500 | 1000 gold, 20 manpower | 500 gold per day |
| Ironworks | site | 2×1 | (1, 1) | 1000 | 500 gold, 10 manpower | 2 metals per day |
| Quarry | site | 2×1 | (1, 1) | 1000 | 500 gold, 10 manpower | 2 materials per day |
| Farm | site | 2×1 | (0, 1) | 700 | 400 gold, 5 manpower | 10 food per day |
| Village | site | 2×1 | (0, 1) | 900 | 800 gold, 5 manpower | 5 manpower per day |
| Watchtower | building | 1×1 | (0, 1) | 500 | 300 gold, 5 manpower | Vision radius 8 |
| Storehouse | building | 2×1 | (0, 1) | 800 | 500 gold, 5 manpower | +25 % income of the territory's sites |
| Market | building | 2×2 | (0, 2) | 600 | – | Trades resources for half of their value |
| Mercenary camp | building | 2×1 | (0, 1) | 900 | – | Hires out 2 unit types, new ones every week |
| Training ground | building | 2×1 | (1, 1) | 800 | – | 500 experience, once per hero |
| Resource pile (one per resource) | pickup | 1×1 | (0, 0) | 300 | – | 500 gold, 5 metals, 5 materials, 20 food or 10 manpower |
| Treasure chest | pickup | 1×1 | (0, 0) | 1000 | – | 1000 gold or 500 experience |

---

## 7. Artifacts (*Planned*)

Artifact pickups, rarity and hero equipment come with [heroes.md](heroes.md).

---

## 8. Data

- `data/adventure/objects/<id>.tres` (object types) and `data/adventure/resources/<id>.tres` (resources).
- Definition classes are in `sim/data/adventure/`. Icons, colours and models are client data, keyed by the object's id.
- A map stores *which* objects stand where ([strategic-map-generation.md](strategic-map-generation.md) §7). Who owns
  them, which pickups are taken and which guards are beaten is match state, saved separately.

---

## 9. Open questions

- Are buildings with passive effects claimed like resource sites (§3)? (Proposed: yes.)
- When a node changes hands, do its claimed sites keep their old owner until somebody claims them? (Proposed: yes;
  the new node owner can then pay for them.)
- Is the claim price paid at once and the site yours the same day? (Proposed: yes, income from that day's end.)
