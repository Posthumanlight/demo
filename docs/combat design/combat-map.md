# Combat map

**Status:** Implemented. Sections marked *Future* are designed but not active yet.
Rules are covered by tests in `godot_files/tests/sim/`; numeric examples in this doc are tests too.

The combat map is the tactical layer of Metawars: when armies meet on the adventure map, the fight is played
on a separate square-grid battle board (HOMM3-style structure, WH40k-style feel). This document specifies the
board, terrain, how units occupy it and how they move across it.

---

## 1. Purpose & scope

**In this feature**
- Square battle grid with data-driven terrain types.
- Units with square footprints (1x1, 2x2, 3x3).
- N-sided battles with alliances.
- Movement: costs, budgets, blocking, passing through allies, flying.
- Zone of control as a *computed area* (no rule attached yet).
- Move orders with authoritative validation, and movement events for presentation.
- A sandbox scene to try all of the above.

**Not in this feature** (see [§15](#15-out-of-scope--future))
Initiative order and turns, attacks, line of sight and cover (terrain `sight` is defined here, §3), the ZoC
movement rule, a map editor, networking.

---

## 2. Grid & coordinates

- The board is a rectangle of `width × height` square cells.
- A cell is addressed by integer coordinates `(x, y)` (`Vector2i`). Origin `(0, 0)` is the **top-left** cell;
  `x` grows to the right (columns), `y` grows downward (rows).
- Per-cell data is stored **row-major**: `index = y * width + x`.
- Every cell has up to **8 neighbours**. Directions are always processed in this fixed order:

  | # | Name | Offset |
  |---|------|--------|
  | 0 | N  | (0, −1) |
  | 1 | NE | (1, −1) |
  | 2 | E  | (1, 0) |
  | 3 | SE | (1, 1) |
  | 4 | S  | (0, 1) |
  | 5 | SW | (−1, 1) |
  | 6 | W  | (−1, 0) |
  | 7 | NW | (−1, −1) |

  N, E, S, W are **orthogonal**; NE, SE, SW, NW are **diagonal**.

---

## 3. Terrain

Terrain is data-driven: each **terrain type** is a definition with these properties:

| Property | Meaning |
|----------|---------|
| `id` | Stable identifier (`snake_case`). |
| `passable` | Whether ground units may enter or stand on it. |
| `move_cost_multiplier` | Integer ≥ 1. Multiplies the cost of steps entering this terrain (§6). |
| `sight` | Its effect on line of sight: `clear`, `blocks` or `conceals` ([attacks-and-damage.md](attacks-and-damage.md) §3). |

### Sight

- **There is no height.** All units always stand at ground level; the board has no hills or platforms to walk on,
  and line of sight is binary.
- `clear`: no effect. `blocks`: a line passing through the cell is blocked. `conceals`: a line passing through
  is not blocked, but a unit whose whole footprint stands on such cells can't see or be seen.
- **Blocking terrain must be impassable, concealing terrain must be passable.** Map data that breaks this is
  invalid.
- Sight is a property of the terrain *type*, not of individual cells. How tall a wall looks is a client-side
  visual (`TerrainPalette`), keyed by the terrain id.

### Demo terrain types

| ASCII | id | Passable | Cost multiplier | Sight | Notes |
|-------|----|----------|-----------------|-------|-------|
| `.` | `open` | yes | ×1 | clear | |
| `,` | `rough` | yes | ×2 | clear | Debris, craters, mud. |
| `~` | `water` | no | – | clear | Blocks ground movement, never blocks sight. Flyers cross it but can't land. |
| `w` | `low_wall` | no | – | clear | A barricade: blocks movement, not sight. |
| `W` | `high_wall` | no | – | blocks | |
| `^` | `forest` | yes | ×1 | conceals | Hides units standing fully inside it. |

---

## 4. Units on the grid

- A unit occupies a **square footprint** of `size × size` cells, `size ∈ {1, 2, 3}`. There is no facing and
  no rotation; rectangles are not supported.
- A unit's position is its **anchor**: the top-left cell of its footprint (minimum `x`, minimum `y`).
  The footprint is all cells from `anchor` to `anchor + (size − 1, size − 1)`.
- The whole footprint must always be inside the board.
- **Occupancy:** each cell holds at most one unit. Two units' footprints never overlap when standing still.
- Units stand on passable terrain only.

```
2x2 unit "B" anchored at (2,1):     3x3 unit "C" anchored at (0,0):
  . . . . .                           C C C .
  . . B B .                           C C C .
  . . B B .                           C C C .
  . . . . .                           . . . .
```

---

## 5. Sides

- A battle has **N sides** (N ≥ 2; free-for-all and team battles are both possible). Code and rules must
  never assume exactly two sides.
- Sides can be grouped into **alliances**. Relations between two sides:
  - **friendly**: the same side, or sides in the same alliance;
  - **hostile**: everything else.
- Movement uses relations, never side numbers directly: "allies" below means *friendly units*, "enemies"
  means *hostile units*.

---

## 6. Movement

### 6.1 Costs and budget

All movement uses **integer cost units**:

| Step | Base cost |
|------|-----------|
| Orthogonal | **2** |
| Diagonal | **3** |

(Diagonals cost 1.5× an orthogonal step, which keeps movement areas round and avoids fractions.)

- A unit's `move` stat is given **in tiles**. Its **movement budget** is `move × 2` cost units.
  Example: `move 5` → budget 10 → 5 orthogonal steps, or 3 diagonal steps (9), or 2 diagonal + 2 orthogonal (10).
- A move is a sequence of single steps to neighbouring anchor positions. The sum of step costs must not exceed
  the budget. Moving less than the full budget is allowed. Unused budget is lost (no partial moves yet).

### 6.2 Terrain cost

- A step's cost = base cost × the **highest** `move_cost_multiplier` among the cells the footprint **enters**
  in that step (cells covered after the step that weren't covered before it).
- Leaving terrain is free; only entering matters.

```
1x1 unit, budget 10, entering rough (,) costs double:

  A , . .        A→E (orthogonal into rough): 2 × 2 = 4
  . . . .        A→SE (diagonal into open):   3 × 1 = 3
```

### 6.3 Blocking (ground units)

- Every cell the footprint enters must be **passable** terrain.
- **Enemies block:** a ground unit can never move its footprint onto a cell occupied by a hostile unit.
- **Allies pass through:** a ground unit may move through cells occupied by friendly units, but may not
  **stop** on them (§6.5).
- A unit's own current cells never block it.

### 6.4 No corner cutting (ground units)

A diagonal step is allowed only if **both** orthogonal "corner" positions could be passed through. For a step
from anchor `A` in direction `(dx, dy)`, the two corner positions are anchors `A + (dx, 0)` and `A + (0, dy)`;
the footprint at each of those positions must be inside the board, on passable terrain and free of enemies.

```
1x1 unit A, wall W:

  A W        A→SE is NOT allowed: corner (1,0) is a wall.
  . .

  A .        A→SE is NOT allowed: corner (0,1) holds enemy E.
  E .

  A .        A→SE IS allowed: corner (0,1) holds ally F (allies can be passed through).
  F .
```

### 6.5 Stopping

A unit may end its move at an anchor only if:
- every footprint cell is passable terrain, and
- no footprint cell is occupied by any other unit (friendly or hostile).

### 6.6 Multi-tile units

The same rules apply to the whole footprint. In practice a large unit needs a **clear corridor as wide as
itself**:

```
Wall with a 1-wide gap at x=3:

  . . . . . .
  W W W . W W     1x1 units fit through the gap.
  . . . . . .     A 2x2 unit does not: any footprint position in the
                  wall row overlaps a wall cell.
```

### 6.7 Worked example

```
1x1 ground unit A, budget 10 (move 5).

Map:              Cheapest cost to reach each cell:

  A . , .           0  2  6  8
  . W . .           2  -  8  9
  . . . .           4  6  8 10
```
- `(1,1)` is a wall: unreachable.
- `(2,0)` is rough: `(1,0)` costs 2, then entering rough costs 2 × 2 = 4 → **6**.
- `(1,2)`: the diagonal from `(0,1)` would cut the wall corner `(1,1)`, so the route goes `(0,1) → (0,2) → (1,2)` → **6**.
- `(2,1)`: the diagonal from `(1,0)` would also cut the wall corner, so it is reached from `(2,0)` → 6 + 2 = **8**.
- `(3,1)`: diagonal from `(2,0)` (corners `(3,0)` and `(2,1)` are open) → 6 + 3 = **9**.
- `(3,2)`: exactly 10 = the whole budget, still reachable.

This example is also an automated test.

---

## 7. Movement modes

A unit's **movement mode** selects which movement rules apply to it.

### Ground (default)
All rules in §6 apply.

### Flying
- Every step costs the **base cost only** (2 / 3); terrain multipliers are ignored.
- In flight, a flyer ignores **impassable terrain, all units (friendly and hostile) and corner cutting**.
- The footprint must stay inside the board on every step.
- **Landing** follows §6.5: all footprint cells must be passable terrain and unoccupied. A flyer can cross
  water and walls but cannot end its move on them.
- When the ZoC rule is activated (*Future*), **flyers respect ZoC** like ground units, unless a tag says
  otherwise (§9).

### Adding modes
New modes (e.g. hover, teleport) are added as new rule combinations without changing existing modes.

---

## 8. Zone of control

**Status: the zone is computed and can be displayed. No movement rule uses it yet (*Future*).**

- A unit's **zone of control (ZoC)** is the ring of cells directly around its footprint, diagonals included,
  clipped to the board. It does not include the footprint itself.
- For a given side, the **hostile ZoC** is the union of the ZoC of all units hostile to that side. Friendly
  units' ZoC is irrelevant to that side.

```
ZoC (z) of a 2x2 enemy E:

  . . . . . .
  . z z z z .
  . z E E z .
  . z E E z .
  . z z z z .
  . . . . . .
```

### Planned rule (*Future*)
- Entering a cell in hostile ZoC ends the unit's move.
- Applies to ground units **and flyers**.
- Units with the tag `ignores_zoc` are not affected.
- The exact trigger (see [§16](#16-open-questions)) is decided when the rule is built.

---

## 9. Unit tags

- Tags are labels on a unit type (`snake_case`, e.g. `ignores_zoc`). Rules check tags to grant
  exceptions, instead of special-casing unit types. The full tag system (tags granting tags, tags on
  abilities, effects and terrain, tag queries) is in [tags.md](tags.md).
- A tag has no effect until some rule checks it.

| Tag | Effect | Status |
|-----|--------|--------|
| `ignores_zoc` | Unit is not stopped by hostile ZoC. | *Future* (ZoC rule) |
| `towering`, `artillery`, `ignores_line_of_sight`, `always_visible`, `blocks_sight`, `never_blocks_sight` | Line-of-sight exemptions and blocking overrides ([attacks-and-damage.md](attacks-and-damage.md) §3). | Implemented |

---

## 10. Orders & validation

- Players (and AI) act by submitting **orders**. A **move order** contains the unit and the **full path**:
  the sequence of anchor positions the unit steps through, excluding its starting position.
- The client uses pathfinding to *propose* a path (usually the cheapest). The authoritative side
  (the server, or the local game in single-player) **validates the path step by step** with the same rules,
  instead of re-running pathfinding. That way different pathfinding tie-breaks on different machines can never
  cause disagreement.
- Validation checks, in order:

  | Error | When |
  |-------|------|
  | `UNKNOWN_UNIT` | The unit doesn't exist. |
  | `EMPTY_PATH` | The path has no steps. |
  | `NOT_ADJACENT` | A step isn't one of the 8 neighbours of the previous anchor. |
  | `BLOCKED` | A step breaks a movement rule (bounds, terrain, enemy, corner). |
  | `OVER_BUDGET` | The total cost exceeds the movement budget. |
  | `MOVEMENT_ENDED` | The path continues after a position where movement must end (reserved for ZoC). |
  | `CANNOT_STOP` | The final position isn't a legal place to stop (§6.5). |

- An invalid order changes nothing. A valid order moves the unit and produces a movement event (§12).

---

## 11. Determinism

The battle must produce identical results on every machine (server authority, replays):
- All costs and budgets are integers.
- Directions are always processed in the order of §2.
- Pathfinding breaks ties between equally cheap routes deterministically (by the order positions were
  discovered); never by hash order or timing.
- Units are processed in ascending unit-id order whenever order matters.
- Movement never uses physics, frame time or randomness.

---

## 12. Events & presentation

- Applying an order produces **events** describing what happened. A move produces
  `UnitMoved(unit, from, path)`.
- The client animates **only from events**: it never decides on its own where a unit ends up. The same events
  will later be sent over the network and stored for replays.

---

## 13. Map data format

- A **battle map** definition holds `width`, `height`, a palette of terrain types and one palette index per
  cell (row-major). It has no per-cell sight or cost: both come from the terrain type.
- A **battle scenario** combines a map with **unit placements** (unit type, side, anchor), **alliances**
  (groups of side ids), commander placements and, optionally, its **objectives**: objective sites (one tile each,
  by id and cell), each side's primary objective, the secondary pool, the hand size, the VP cap and the round limit
  ([objectives-and-victory.md](objectives-and-victory.md) §3). Sites belong to the scenario, not the map, so a map
  can be reused with other objectives.
- A scenario may also carry **deploy zones**, one per alliance slot (the alliance's sides and the cells where they
  may place units). When it does, every placement must lie inside its side's zone. Generated maps
  ([procedural-battle-maps.md](procedural-battle-maps.md)) always come with zones; the hand-made demo has none.
- Maps can be authored as ASCII text using the legend in §3 and converted to map definitions by tooling.
  Every row must have the same length. The demo map and scenario are generated by
  `godot_files/tools/generate_demo_content.gd`; terrain and unit types are hand-tuned files in
  `godot_files/data/terrain/` and `godot_files/data/units/`.

---

## 14. Sandbox demo

On a generated map the sandbox opens with turn 0 ([deployment.md](deployment.md) §6), including demo buttons to add
and remove units.

A debug scene for trying the rules. It uses this 16×12 map:

```
   x 0123456789012345
y 0  ............^^^.
  1  ..,,,.......^^^.
  2  ..,,,.....~~....
  3  ..........~~..w.
  4  .....w....~~..w.
  5  WWW.WWWWW.~~..w.
  6  ..........~~....
  7  ..,,......~~,,..
  8  ..,,......~~,,..
  9  ..........~~....
 10  ................
 11  ................
```

- A high wall (row 5) has 1-wide gaps at x=3 and x=9: 1x1 units pass, 2x2 units must go around.
- A water channel (x=10–11) blocks ground units between rows 2–9; flyers cross it but can't land in it.
- A forest patch (x=12–14, rows 0–1) hides units standing fully inside it. The low walls (x=14, rows 3–5) block
  movement but not sight.
- Three sides: sides 1 and 2 are allied, side 3 is hostile to both.
- Three objective sites ([objectives-and-victory.md](objectives-and-victory.md) §3.4): **A** at (2, 3) (west),
  **B** at (9, 6) (centre, below the wall gap), **C** at (14, 10) (east). Side 1 and side 3 play "Take and hold",
  side 2 "Destroy the enemy"; VP cap 60, round limit 8, 2 secondaries per side.

| Unit | Side | Size | Move | Mode | Tags | Start |
|------|------|------|------|------|------|-------|
Every side fields the Empire's two modelled units: a Magi Noviate stack (ranged, 6 creatures) and an Assassin stack
(melee, 4 creatures). The demo-only units (trooper, walker, gunship, titan) stay in `data/units/demo/` for tests and
the deployment panel's type picker.

| Unit | Side | Size | Move | Mode | Count | Start |
|------|------|------|------|------|-------|-------|
| Magi Noviate | 1 | 1x1 | 4 | ground | 6 | (0, 7) |
| Assassin | 1 | 1x1 | 6 | ground | 4 | (1, 8) |
| Magi Noviate | 2 | 1x1 | 4 | ground | 6 | (4, 9) |
| Assassin | 2 | 1x1 | 6 | ground | 4 | (6, 10) |
| Magi Noviate | 3 | 1x1 | 4 | ground | 6 | (6, 1) |
| Assassin | 3 | 1x1 | 6 | ground | 4 | (8, 2) |

Overlay colours: see [combat-ui.md §2](combat-ui.md#2-highlights) (the highlight layers, their looks and draw
order).

**Controls:** tap any unit (any side) to select it and see its reachable cells; tap a reachable cell to preview
the path; tap the same cell again to confirm. Tap elsewhere or press *Deselect* to cancel. A toggle shows the
hostile ZoC of the selected unit's side.

---

## 15. Out of scope / future

The rest of the combat system is specified in the other combat docs ([combat-overview.md](combat-overview.md)).

- **Turns:** rounds in speed order, move + `actions_per_turn` actions (default 1) ([turn-order-and-actions.md](turn-order-and-actions.md)).
  A unit's movement allowance and footprint size are the `movement` and `size` stats ([units-and-stats.md](units-and-stats.md)).
- **Line of sight:** binary. `blocks` terrain (§3) and units hostile to the viewer block; `conceals` terrain hides
  units fully inside it; tags exempt or override ([attacks-and-damage.md](attacks-and-damage.md) §3). Cover is not
  part of the design.
- **ZoC movement rule** (§8) and the `ignores_zoc` tag.
- **Partial moves** (move, act, continue).
- **Map editor**; procedural battle maps ([procedural-battle-maps.md](procedural-battle-maps.md), Draft).
- **Reuse for the adventure map** where the rules fit.

---

## 16. Open questions

- ZoC trigger details: does a unit that *starts* in enemy ZoC have to stop on its first step if it stays in
  ZoC? Does moving from one ZoC cell to another count as "entering"?
- Should flyers pay extra to take off or land?
- Do large units (3x3) get any special interaction with low walls (e.g. stepping over `low_wall`)?
- Should allies be allowed to "swap" places?
