# Adventure map

**Status:** Draft. Items marked **Proposed** are listed under *Open questions*.

The adventure map is the board of the strategic layer: a tile map divided into **regions**, each region
divided into **territories**, each territory centred on one **node**. This doc owns the map's structure, its
terrain and movement costs, and where nodes and objects sit. What happens when armies move is in
[map-turns-and-orders.md](map-turns-and-orders.md); ownership and capture are in
[control-nodes-and-cities.md](control-nodes-and-cities.md).

---

## 1. Structure

```
Map
 └─ Region (data-defined, like a HoMM3 template zone)
     └─ Territory (a connected patch of tiles)
         ├─ Node (exactly one: a control node or a city)
         ├─ Objects (resource sites, pickups, buildings) and neutral guards
         └─ Empty tiles
```

- **Every passable tile belongs to exactly one territory.** Impassable tiles (mountains, deep water, dense
  forest, ruins, map edge filler) may belong to no territory; they only shape borders.
- **Every territory belongs to exactly one region** and has **exactly one node**.
- A territory's owner is its node's owner ([control-nodes-and-cities.md](control-nodes-and-cities.md)).
  Neutral nodes make neutral territory.

---

## 2. Tiles

- Square tiles, `Vector2i`, origin top-left, y down, as on the battle grid.
- **8-directional movement**, steps cost **2 orthogonal / 3 diagonal** before terrain, the same convention as
  the battle grid (`GridMath`). One step convention in the whole game. **Proposed.**
- A tile holds at most one army, or one object footprint cell (§5). Own and allied armies may move through each
  other's tiles but never stop on the same tile (merging is an explicit order, [armies.md](armies.md)).
- A diagonal step between two blocked tiles is allowed. That is why ridges between territories must also be closed
  diagonally (§4).
- **Proportions.** The territory of a control node has about **220 walkable tiles** and 8–10 objects (guards included),
  a city's about 346 and twice the objects. About 70 % of a map is walkable. A generated map's size follows from its
  template: 72×72 for 3 regions, 112×112 for 7, 128×128 for 9
  ([strategic-map-generation.md](strategic-map-generation.md) §2).

---

## 3. Regions

A region is a data-defined group of territories. It is the unit the map designer (or the template,
[strategic-map-generation.md](strategic-map-generation.md)) works with, and the unit fog of war reveals.

| Field | Meaning |
|-------|---------|
| `id`, `name` | Stable id and the name players see. |
| `territories` | Its territories (§4); typically 1 city and 3–5 control nodes. |
| `theme` | Dominant terrain and look (and so the usual battle map preset, [battle-integration.md](battle-integration.md)). |
| `content` | How many and which objects it holds (resource sites, pickups, buildings). |
| `guard_level` | Strength of its neutral guards, 0–5 ([neutrals.md](neutrals.md)). |
| `start_slot` | The player slot that starts here, or none. |
| `reveal_threshold` | Share of its nodes a player must own to know the whole region; default **50 %** ([fog-of-war.md](fog-of-war.md)). Added to the map data with the fog of war. |

---

## 4. Territories and the territory graph

- A territory is a **connected** set of passable tiles (connected by 8-directional steps) around its node.
- Two territories are **linked** when an army can step directly from a tile of one to a tile of the other.
  The links form the **territory graph**.
- Inside a region, territories are densely linked (a territory typically borders 2–4 others of its region). A linked
  border is **open land**; ridges or water stand only between neighbours that are not linked.
- Regions are walled off from each other. Between them there are only **1–2 crossings**: short corridors where the two
  regions touch. Crossings are usually guarded ([neutrals.md](neutrals.md)) and are the strategic chokepoints of the
  map.
- **The graph is declared, the tiles realise it.** A map (or template) declares the regions, territories and
  their links; the tiles must produce exactly those links: no accidental passage between territories that are
  not linked, and every declared link walkable. A map check verifies it, for generated and hand-made maps alike.

Why a declared graph: the AI, the map generator and the players all reason about territories, so the links must
be deliberate. A diagonal gap in a mountain ridge must never open an unplanned route between regions.

---

## 5. Nodes and objects on tiles

- A **node** occupies a small footprint near its territory's centre (2×2 for a control node, 5×5 for a city) with one
  **entrance tile** in front. Armies interact with a node only by moving onto its entrance:
  entering an own or allied node, or starting a siege of a hostile one ([sieges.md](sieges.md)). The footprint's
  other tiles are impassable.
- **Objects** work the same way: a footprint and a **visit tile**. Moving onto the visit tile is the visit (pick up a
  resource pile, claim a mine, enter a market). Pickups vanish when taken. What each object does, and how resource
  sites are claimed with or without an army, is in [items-and-map-sites.md](items-and-map-sites.md).
- One can always walk around a node or a solid object: the ring of tiles around its footprint is free.
- **Neutral guards** stand next to the visit tile of what they guard, or in the middle of a crossing, and stop armies
  that come next to them ([map-turns-and-orders.md](map-turns-and-orders.md) §4.3, [neutrals.md](neutrals.md)).
- Every node, object and guard has a stable id; ties between them are broken by that id.

---

## 6. Terrain

Adventure terrain is separate from battle terrain: it describes how land looks and moves on the map, and which
battle map a fight there uses.

| Field | Meaning |
|-------|---------|
| `id` | e.g. `grass`, `road`, `rough`, `forest`, `swamp`, `snow`, `sand`, `water`, `mountain`, `dense_forest`, `ruins` |
| `passable` | `false` for the barriers: `mountain`, `water`, `dense_forest` and `ruins`. |
| `move_cost` | Integer multiplier of the step cost. |
| `battle_preset` | The battle map generator preset used for fights on this tile ([battle-integration.md](battle-integration.md)). |

Movement cost of a step = step cost (2 or 3) × the **destination** tile's `move_cost`. **Proposed** values:

| Terrain | `move_cost` | Orthogonal step | Diagonal step |
|---------|-------------|-----------------|---------------|
| road | 1 | 2 | 3 |
| grass, sand, dirt | 2 | 4 | 6 |
| rough, forest, snow | 3 | 6 | 9 |
| swamp | 4 | 8 | 12 |

A hero's daily movement points are in [heroes.md](heroes.md) §3; how talents, items or unit types change terrain costs (e.g. a
"pathfinding" talent, a swamp-dwelling faction) will be in [hero-talents.md](hero-talents.md).
Terrain costs are rules data (`.tres`), so a faction modifier is a stat modifier, never a special case.

The four **barrier** terrains block in the same way and differ only in look. `forest` slows an army down, `dense_forest`
stops it. How each terrain looks is in [world-map-view.md](world-map-view.md) §4, which barrier stands where in
[strategic-map-generation.md](strategic-map-generation.md) §5.1.

---

## 7. Worked example

One region (`R2`) with four territories, linked to region `R1` through one crossing. Legend: `A`–`D`
territory tiles, `N` node footprint, `e` node entrance, `$` resource site, `v` its visit tile, `g` guard,
`^` mountain, `=` road, `x` crossing.

```
    0         1         2
    012345678901234567890123
 0  ^^^^^^^^^^^^^^^^^^^^^^^^
 1  ^AAAAAAAAA^BBBBBBBBBBBB^
 2  ^AANNAAAAA^BBBBB$$BBBBB^
 3  ^AANNAAAA==BBNNBBvBBBBB^      Graph:  A ─ B
 4  ^AAeAA====ABBNNBBBBBBBB^              │   │
 5  ^AAAA=AAAA^BBeBBBBBBBBB^              C ─ D ─(crossing)─ R1
 6  ^^^^=^^^^^^^BBBBBBBBBBB^
 7  ^CCC=CCCCCC^DDDDDDDDDDD^
 8  ^CCNN=CCCCCC=DDNNNNNDDg^
 9  ^CCNN=========DNNNNNDDxx  → R1
10  ^CCeCCCCCCCCC^DNNNNNDDD^
11  ^CCCCCCCCCCCC^DNNNNNDDD^
12  ^CCCCCCCCCCCC^DNNNNNDDD^
13  ^CCCCCCCCCCCC^DDDeDDDDD^
14  ^CCCCCCCCCCCC^DDDDDDDDD^
15  ^^^^^^^^^^^^^^^^^^^^^^^^
```

- Road tiles (`=`) belong to the territory around them; the letter is hidden by the road.
- `A`–`B` link through the gap in the ridge (rows 3–4); `A`–`C` along the road south (column 4); `C`–`D` along the
  road east (rows 8–9); `B`–`D` where their tiles touch (rows 6–7). `A`–`D` and `B`–`C` are not linked: row 6 is
  mountain up to column 11, so no tile of `B` touches a tile of `C`, even diagonally. Had row 6 column 11 been a
  `B` tile, it would touch `C` at row 7 column 10 diagonally, and the check (§4) would fail the map.
- `D`'s node is a city (5×5); the others are control nodes (2×2).
- The guard `g` stands next to the crossing `x` that leads to region `R1`.

---

## 8. Data shape

- `data/adventure/terrain/<id>.tres`: adventure terrain types (§6). Objects, resources, themes and content profiles
  lie beside it, templates in `data/adventure/templates/<id>.json`.
- A map is one `.mwmap` file ([strategic-map-generation.md](strategic-map-generation.md) §7): tile terrain, regions,
  territories, declared links, nodes, objects, guards and player start slots. Hand-made and generated maps use the same
  format. It never changes during a match; owners and taken objects are match state.
- Definition classes are in `sim/data/adventure/`, the map model and the generator in `sim/adventure/` (no Nodes, as for
  battles). Client visuals (icons, models, terrain textures) live in `client/`, keyed by id.

---

## 9. Open questions

(Settled in milestone 16: the declared territory graph, checked against the tiles (§4); open borders inside a region
(§4); node footprints with one entrance (§5); proportions and map sizes (§2).)

- Square tiles with 8 directions and the battle grid's 2/3 step cost (§2)? Hex tiles would make movement more even,
  but would share nothing with the battle grid. (Proposed: square.)
- Terrain move costs (§6): destination tile's cost, values in the table?
- Underground level, water and ships: out of scope for now? (Proposed: yes, no naval movement in v1.)
- May armies end the day in a territory they don't own without starting a siege? (Proposed: yes, anywhere
  passable; only the node entrance triggers a siege.)
