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
         ├─ Objects (resource sites, pickups, unique buildings, guards)
         └─ Empty tiles
```

- **Every passable tile belongs to exactly one territory.** Impassable tiles (mountains, deep water, map edge
  filler) may belong to no territory; they only shape borders.
- **Every territory belongs to exactly one region** and has **exactly one node**.
- A territory's owner is its node's owner ([control-nodes-and-cities.md](control-nodes-and-cities.md)).
  Neutral nodes make neutral territory.

---

## 2. Tiles

- Square tiles, `Vector2i`, origin top-left, y down, as on the battle grid.
- **8-directional movement**, steps cost **2 orthogonal / 3 diagonal** before terrain, the same convention as
  the battle grid (`GridMath`). One step convention in the whole game. **Proposed.**
- A tile holds at most one army, or one object footprint cell (§5). Own and allied armies may move through each
  other's tiles but never end the day on the same tile (merging is an explicit order, [armies.md](armies.md)).

---

## 3. Regions

A region is a data-defined group of territories. It is the unit the map designer (or the template,
[strategic-map-generation.md](strategic-map-generation.md)) works with, and the unit fog of war reveals.

| Field | Meaning |
|-------|---------|
| `id` | Stable id. |
| `territories` | Its territories (§4). |
| `theme` | Dominant terrain and look (and so the usual battle map preset, [battle-integration.md](battle-integration.md)). |
| `richness` | How many and which objects it holds (resource sites, pickups, unique buildings). |
| `guard_level` | Strength of its neutral guards ([neutrals.md](neutrals.md)). |
| `start_of` | The player slot that starts here, or none. |
| `reveal_threshold` | Share of its nodes a player must own to know the whole region; default **50 %** ([fog-of-war.md](fog-of-war.md)). |

---

## 4. Territories and the territory graph

- A territory is a **connected** set of passable tiles (connected by 8-directional steps) around its node.
- Two territories are **linked** when an army can step directly from a tile of one to a tile of the other.
  The links form the **territory graph**.
- Inside a region, territories are densely linked (a territory typically borders 2–4 others of its region).
- Between regions there are only **1–2 crossings**: short corridors where the two regions touch. Crossings are
  usually guarded ([neutrals.md](neutrals.md)) and are the strategic chokepoints of the map.
- **The graph is declared, the tiles realise it.** A map (or template) declares the regions, territories and
  their links; the tiles must produce exactly those links: no accidental passage between territories that are
  not linked, and every declared link walkable. A map check verifies it, as the battle map generator verifies its
  maps (measure → check). **Proposed.**

Why a declared graph: the AI, the map generator and the players all reason about territories, so the links must
be deliberate. A diagonal gap in a mountain ridge must never open an unplanned route between regions.

---

## 5. Nodes and objects on tiles

- A **node** occupies a small footprint at its territory's centre (Proposed: 2×2 for a control node, 3×3 for a
  city) with one **entrance tile** in front. Armies interact with a node only by moving onto its entrance:
  entering an own or allied node, or starting a siege of a hostile one ([sieges.md](sieges.md)). The footprint's
  other tiles are impassable.
- **Objects** work the same way: a footprint (often 1×1) and a **visit tile**. Moving onto the visit tile is the
  visit (pick up a resource pile, flag a mine, enter a shrine). Pickups vanish when taken.
- **Neutral guards** stand on a tile next to what they guard and stop armies that come next to them
  ([map-turns-and-orders.md](map-turns-and-orders.md) §4.3, [neutrals.md](neutrals.md)).
- Every node, object and guard has a stable id; ties between them are broken by that id.

---

## 6. Terrain

Adventure terrain is separate from battle terrain: it describes how land looks and moves on the map, and which
battle map a fight there uses.

| Field | Meaning |
|-------|---------|
| `id` | e.g. `grass`, `road`, `rough`, `forest`, `swamp`, `snow`, `sand`, `water`, `mountain` |
| `passable` | `false` for mountains and deep water. |
| `move_cost` | Integer multiplier of the step cost. |
| `battle_preset` | The battle map generator preset used for fights on this tile ([battle-integration.md](battle-integration.md)). |

Movement cost of a step = step cost (2 or 3) × the **destination** tile's `move_cost`. **Proposed** values:

| Terrain | `move_cost` | Orthogonal step | Diagonal step |
|---------|-------------|-----------------|---------------|
| road | 1 | 2 | 3 |
| grass, sand, dirt | 2 | 4 | 6 |
| rough, forest, snow | 3 | 6 | 9 |
| swamp | 4 | 8 | 12 |

A hero's daily movement points and how talents, items or unit types change terrain costs (e.g. a
"pathfinding" talent, a swamp-dwelling faction) are in [armies.md](armies.md) and [hero-talents.md](hero-talents.md).
Terrain costs are rules data (`.tres`), so a faction modifier is a stat modifier, never a special case.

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
 2  ^AANNAAAAA^BBBBB$vBBBBB^
 3  ^AANNAAAA==BBNNNBBBBBBB^      Graph:  A ─ B
 4  ^AAeAA====ABBNNNBBBBBBB^              │   │
 5  ^AAAA=AAAA^BBNNNBBBBBBB^              C ─ D ─(crossing)─ R1
 6  ^^^^=^^^^^^^BBeBBBBBBBB^
 7  ^CCC=CCCCCC^DDDDDDDDDDD^
 8  ^CCNN=CCCCCC=DDNNDDDDDg^
 9  ^CCNN=========DNNDDDDDxx  → R1
10  ^CCeCCCCCCCCC^DeDDDDDDD^
11  ^^^^^^^^^^^^^^^^^^^^^^^^
```

- Road tiles (`=`) belong to the territory around them; the letter is hidden by the road.
- `A`–`B` link through the gap in the ridge (rows 3–4); `A`–`C` along the road south (column 4); `C`–`D` along the
  road east (rows 8–9); `B`–`D` where their tiles touch (rows 6–7). `A`–`D` and `B`–`C` are not linked: row 6 is
  mountain up to column 11, so no tile of `B` touches a tile of `C`, even diagonally. Had row 6 column 11 been a
  `B` tile, it would touch `C` at row 7 column 10 diagonally, and the check (§4) would fail the map.
- `B`'s node is a city (3×3); the others are control nodes (2×2).
- The guard `g` stands next to the crossing `x` that leads to region `R1`.

---

## 8. Data shape (Proposed)

- `data/adventure/terrain/<id>.tres`: adventure terrain types (§6).
- `data/adventure/maps/<id>.tres`: a hand-made map: tile terrain, regions, territories (tile sets), declared
  links, nodes, objects, guards and player start slots. Generated maps produce the same structure.
- Definition classes in `sim/data/` beside the battle ones; runtime state in a new `sim/adventure/` (no Nodes,
  as for battles). Client visuals (models for nodes and objects, terrain textures) live in `client/`, keyed by id.

---

## 9. Open questions

- Square tiles with 8 directions and the battle grid's 2/3 step cost (§2)? Hex tiles would make movement more even,
  but would share nothing with the battle grid. (Proposed: square.)
- Is the territory graph declared by the map and checked against the tiles (§4)? (Proposed: yes.)
- Node footprints 2×2 / 3×3 with one entrance (§5)?
- Terrain move costs (§6): destination tile's cost, values in the table?
- Underground level, water and ships: out of scope for now? (Proposed: yes, no naval movement in v1.)
- May armies end the day in a territory they don't own without starting a siege? (Proposed: yes, anywhere
  passable; only the node entrance triggers a siege.)
