# Procedural battle maps

**Status:** Implemented for milestone 9: the presets *open*, *chokepoints* and *flanks* (§9.1, §9.2, §9.6);
1v1 between **alliances** (§4.2); `POINT` and `MIRROR` symmetry (§4.1); the *plains* biome (§5.5); feature stamps
(§5.6); the full measure → repair → reroll → fallback loop (§6, §7); deploy zones in scenarios and automatic
deployment into them; generating a battle from the sandbox. *Future*: the other presets, other side layouts,
other biomes, asymmetry swaps, raised ground, the player deployment step. Decisions still marked **Proposed** are
listed in [§13](#13-open-questions).

When armies meet on the adventure map, the battle needs a board. Hand-made maps don't scale to every
encounter, so the server generates one: random, but **fair by construction**, always offering **several routes
between the armies**, and shaped by a **preset** (open field, chokepoints, king of the hill…) that gives each
battle a recognisable tactical character.

The generator only produces data the game already understands: a `BattleMapDef` (terrain, [combat-map.md](combat-map.md)
§13) plus deployment zones and objective sites. Movement, line of sight and victory rules don't change.

---

## 1. Goals and non-goals

**Goals**
1. **Always playable.** Every side can reach every other side and every objective, with every unit size in
   the battle (1x1, 2x2, 3x3). The generator never hands out a broken map.
2. **Several routes.** The preset sets a minimum number of genuinely separate routes between the armies, and
   how narrow the chokepoints on them may be.
3. **Fair.** For two sides (and 2v2, 4 FFA) the rules layer of the map is **exactly symmetric**. "Somewhat
   symmetric" variety comes from a measured asymmetry budget and from cosmetics (§4.3).
4. **Recognisable presets.** A preset is a data file (`.tres`), so designers tune and add presets without code.
5. **Deterministic and cheap.** Same request + seed + generator version → same map, on any machine. A whole
   generation, retries included, fits well under a second on the server.

**Non-goals (for now)**
- Siege maps (towns with walls and gates), fortified defenders, ambushes: these are *deliberately* asymmetric
  and belong to a later "battle site" feature (§12).
- Raised ground. The board has no walkable height ([combat-map.md](combat-map.md) §3), so "the hill" in
  *king of the hill* is an objective area, not elevation (§9.4, and §13 for the question).
- A player-facing map editor.

---

## 2. Where it runs

- The generator is **pure sim code** (`godot_files/sim/mapgen/`, `RefCounted` classes, no Nodes), like the
  rest of the battle rules. The server runs it when a battle is created; tests and tools run it headless.
- **The generated map is stored, not regenerated.** It becomes part of the battle's initial state, so clients
  get it in the battle snapshot and replays load it from the log. Regenerating from the seed is only for tests,
  debugging and tooling. This means a generator change never breaks an old replay or a battle in progress.
- The generator has **its own random generator** (`MapGenRandom`, seeded from the battle seed and the attempt
  number), separate from `state.random`. Map generation never shifts the battle's combat rolls.
- **Integer-only.** Noise, thresholds and metrics are integers (hash-based value noise, §5.4), not
  `FastNoiseLite`: floats differ between x86 and ARM builds, and an engine noise change would silently change
  maps. A golden test pins the output of a few seeds per preset (like `test_battle_random.gd` does for the RNG).
- `GENERATOR_VERSION` is stored with every generated map and bumped whenever output for the same input changes.

---

## 3. Inputs and outputs

### 3.1 Request (`MapGenRequest`)

| Field | Meaning |
|-------|---------|
| `preset` | A `MapGenPreset` resource (§8). |
| `alliances` | The battle's alliances (groups of side ids, as in the scenario, [combat-map.md](combat-map.md) §5); a side with no allies is an alliance of one. Each alliance gets one slot (§4.2). |
| `max_footprint` | The largest unit `size` in any army (1–3). Lanes, gaps and deploy zones are sized for it. |
| `deploy_area` | Per alliance, the total footprint area of its armies (sum of `size²`), so its deploy zone can hold them. |
| `biome` | Which terrain palette to use (§5.5), from the adventure-map tile where the battle happens. |
| `size_class` | `small` / `medium` / `large`, chosen from army sizes (§3.3). |
| `seed` | 64-bit seed chosen by the server. |

### 3.2 Result (`GeneratedBattleMap`)

| Field | Meaning |
|-------|---------|
| `map` | A `BattleMapDef`, validated (§3 of combat-map.md: passable terrain has height 0, etc.). |
| `deploy_zones` | Per alliance slot: the sides of that alliance and the cells where they may place units. |
| `objective_sites` | One-tile objective sites ([objectives-and-victory.md](objectives-and-victory.md) §3.1), each with a role (`centre`, `flank`, `lane`) and a **reserved area** around the tile, at least `max_footprint` + 2 wide, kept free of obstacles so every unit size can reach the tile and stand on it. Which objective scores there is up to the scenario. |
| `metrics` | The measured report (§6), for logs, tuning and the debug view. |
| `seed`, `attempt`, `generator_version`, `preset_id` | Provenance. |

`BattleScenarioDef` has `deploy_zones` (one per alliance slot: its sides and cells). The scenario's objective sites
are the generated tiles, named `A`, `B`, `C`… in row-major order. **Automatic deployment** places every army in its
alliance's zone: largest stacks first, then placement order, the zone's front columns (facing the enemy) first, then
row-major. The same packing decides whether a zone is big enough (§6.6). A deployment step for players is *Future*
(§12).

### 3.3 Map sizes

| Class | Size | For |
|-------|------|-----|
| small | 17×13 | Skirmishes, few stacks. |
| medium | 21×15 | Typical battles. |
| large | 25×17 | Big armies, many 3x3 units. |

Sizes are **odd**, so the centre of the 180° rotation (and the mirror axis column) is a real cell: a one-tile centre
site is its own image and exactly fair. The class comes from the largest alliance's `deploy_area`: ≤ 20 small,
≤ 40 medium, otherwise large, clamped to the classes the preset allows.

Landscape maps, sides facing each other across the **long** axis, which suits a phone held sideways.
4-side layouts (*Future*) use a square map (§4.2). Each preset may narrow the range (e.g. *flanks* wants extra height).

---

## 4. Symmetry and side layouts

### 4.1 The orbit rule

The generator never writes a single cell. Every write (carve a lane, place a wall, mark an objective) is
applied to the cell's whole **orbit**: the cell and all its images under the map's symmetry group. Random
choices are made once per orbit, from the orbit's **representative** (its lowest row-major index). That gives
exact symmetry with no "generate half, then mirror and stitch" step, and works the same for every group:

| Symmetry | Images of `(x, y)` on a `W×H` map | Use |
|----------|-----------------------------------|-----|
| `POINT` (180° rotation) | `(W−1−x, H−1−y)` | Default for 1v1. Each side's left flank equals the other's left flank. |
| `MIRROR` (across the vertical axis) | `(W−1−x, y)` | Frontline presets (*river*): the bridges sit on the same rows for both sides. |
| `D2` (both mirrors), *Future* | `(W−1−x, y)`, `(x, H−1−y)`, `(W−1−x, H−1−y)` | 2v2 with allies on the same edge. |
| `ROT4` (90° rotation, square maps), *Future* | 4 rotations | 4-side free-for-all. |
| `NONE`, *Future* | — | 3 sides and other odd layouts (§4.2). |

Slots map onto each other the same way, so the W alliance's deploy zone is the image of the E alliance's.

### 4.2 Side layouts

**A slot belongs to an alliance** (general rule): all sides of an alliance share their slot's deploy zone.

| Alliances | Slots | Symmetry | Exact fairness? | Status |
|-----------|-------|----------|-----------------|--------|
| 1v1 (two alliances, any number of sides each) | W edge, E edge | `POINT` or `MIRROR` (preset) | Yes | Implemented |
| 1v1 with a separate zone per allied side | W edge vs E edge split into zones | `POINT` / `MIRROR` between alliances | Between alliances, yes | *Future* |
| 2v2 (allies on one edge each) | NW + SW vs NE + SE | `D2` | Yes | *Future* |
| 4 FFA | Four corners of a square map | `ROT4` | Yes | *Future* |
| 3 FFA | SW, SE corners and N edge centre | `MIRROR` for SW/SE; N slot on the axis | **No**: measured (§6), N slot depth tuned by repair | *Future* |
| 5+ | — | — | — | Not generated: hand-made maps |

Symmetry maps **alliance to alliance**.

*Future:* a square grid has no 3-fold symmetry, so 3 FFA relies on the fairness metrics (§6.3) instead of construction:
the generator moves the N slot along the axis and adjusts lanes until the travel costs between all three pairs
and to the objectives are within tolerance.

### 4.3 "Somewhat symmetric"

The rules layer (passability, move costs, obstacle heights) is exactly symmetric by default. Variety comes
from two places:

1. **Cosmetics (free):** the client picks props, decals and mesh variants per cell from its own seed. A crater
   on one side and rubble on the other, both `rough`, play identically.
2. **Asymmetry budget (measured, *Future*):** a preset may allow `asymmetry_swaps` random swaps after generation, each
   between rules-similar terrains (`open` ↔ `rough`, `low_wall` ↔ `high_wall`). A swap is kept only if the
   map still passes every check and the fairness spreads stay within the preset's tolerance (§6.3). Default
   is 0 for competitive play.

---

## 5. Generation pipeline

Generation is **lay out structure, fill terrain, clean up, measure, repair**. Each step only adds to the
previous one's guarantees.

```
request ─► 1 frame ─► 2 blueprint ─► 3 lanes ─► 4 fill ─► 5 features ─► 6 cleanup ─► measure ─┬─► ok ─► result
                                                                                     ▲         │
                                                                                     └ repair ◄┘ (≤ N rounds,
                                                                                                 then reroll)
```

### 5.1 Frame

Pick the map size from the size class and preset, the symmetry group (§4.2), and the side slots.
Each slot gets a **deploy zone**: a band along its edge (or a corner block), at least `max_footprint` cells
deep, sized so the army fits (§6.6). The zone's inner edge has evenly spaced **exits**, one per planned lane.

### 5.2 Blueprint

The blueprint is a per-cell layer of **roles**, written before any terrain:

| Role | Meaning | Later steps may place |
|------|---------|-----------------------|
| `deploy` | Deploy zone | Open only |
| `objective` | Objective site and its control ring | Open, rough |
| `lane` | Carved route | Open, rough (if the preset allows rough lanes) |
| `keep_open` | Preset-specific clear areas (the *centre* plaza) | Open, rough |
| `barrier` | Preset-specific forced obstacles (the *flanks* block, the *chokepoints* bands, the river) | High obstacle (the biome's `high_obstacle`), except gaps where lanes cross (§5.3) |
| `free` | Everything else | Anything (§5.4) |

Objective sites are placed by rule (§8): `CENTRE` (the symmetry centre cell, its own image), `FLANK` (a pair on
the centre column at ¼ and ¾ of the height, images of each other) and `PER_LANE` (each lane's midpoint, placed by
the lane step). `ON_AXIS` is *Future*. A site is **one tile** (objectives-and-victory.md §3.1); the `objective`
role covers a reserved square `max_footprint` + 2 wide around it, so every unit size can reach the tile and stand
on it.

### 5.3 Lanes

A lane is a carved, protected route from a deploy exit to its target (the opposite exit, or an objective site
for converging presets):

1. **Waypoints.** Pick 1–3 waypoints in the representative half, spread across the map's width (lane *i*
   aims at height `(i + 0.5) / lane_count`), jittered by `lane_wiggle`.
2. **Noisy path.** Join them with A* over a cost field: `1 + noise(cell) × wiggle + spread_penalty`, where
   `spread_penalty` grows near already-carved lanes, so lanes stay apart instead of merging.
3. **Orbit carve.** Stamp the path with a square brush `lane_width` wide (at least `max_footprint`), as orbit
   writes. The lane set is closed under symmetry automatically: carving side 1's lane also carves its image.
4. **Chokes** (presets with chokepoints). **Chokes are designed, not emergent:** they sit where the preset wants
   them and have exactly the width it asked for (`chokes.width`, rolled per lane):
   - where a lane crosses a `barrier` area, the barrier stays except for a gap of the choke width centred on the
     lane's path (this is how *chokepoints* makes its gaps);
   - `chokes.per_lane` adds extra perpendicular choke lines across a lane's middle third, each with a gap;
   - with `chokes.keep_big_route`, the middle lane's gaps are at least `max_footprint` wide, so the largest unit
     keeps exactly one way through.

A lane narrower than `max_footprint` is allowed only if the preset says so (`narrow_lanes_ok`) and at least one
other route stays wide enough for the largest unit (§6.2). *Chokepoints* uses this: 1x1 infantry slips through
narrow gaps while walkers and titans take the long way round.

### 5.4 Terrain fill

Cells with role `free` get terrain from **integer value noise**: a hash of `(seed, cell, octave)` on a coarse
lattice, bilinearly interpolated in fixed point (×1024), two octaves. Thresholds turn the value into a
**terrain role**: `open`, `rough`, `low_obstacle`, `high_obstacle`, `water`. The preset's `fill_weights`
choose the thresholds, so "10 % high obstacles" means 10 % of free cells, whatever the noise looks like
(thresholds are chosen by sorting the noise values, so the percentages are exact).

Then 1–2 rounds of a **cellular automaton** (a cell becomes blocking if ≥ 5 of its 8 neighbours are) clump
obstacles into ruins and walls instead of salt-and-pepper noise. Protected roles (`deploy`, `lane`,
`objective`, `keep_open`) never change.

### 5.5 Biomes

The generator works in terrain **roles**; a `MapGenBiome` resource maps each role to a `TerrainDef`:

| Role | Plains | Ruined city | Marsh |
|------|--------|-------------|-------|
| `open` | `open` | `open` | `open` |
| `rough` | `rough` | `rough` (rubble) | `rough` (mud) |
| `low_obstacle` | `low_wall` (hedge) | `low_wall` (barricade) | `low_wall` |
| `high_obstacle` | `high_wall` (rocks) | `high_wall` (ruins) | `high_wall` (trees) |
| `water` | `water` | — (falls back to `high_obstacle`) | `water` (more of it) |

The biome comes from the adventure-map tile (§12). Visual variety per biome (what a `high_wall` looks like)
stays on the client, keyed by terrain id, as now.

### 5.6 Features

Small hand-authored **stamps** in ASCII (a ruined chapel, a crater ring, a bunker line, a bridge), placed on
`free` cells by orbit writes, with a count range per preset. Stamps add character without code, and the same
format can later hold siege pieces.

### 5.7 Cleanup

- **Pockets:** passable cells that no deploy zone can reach with a 1x1 unit become the biome's
  `high_obstacle` (no unreachable islands).
- **Slivers:** single passable cells between obstacles that no footprint uses become obstacles, and 1-cell
  obstacles inside lanes are removed.
- **Rule validity:** run `BattleMapDef.validate()`.

---

## 6. Measuring a map

Every check runs on the real movement rules: the generator builds a **probe unit** of each size
`s ≤ max_footprint` (ground mode) and runs the existing `Pathfinder` on an empty board, so "reachable" means
exactly what a move order would accept ([combat-map.md](combat-map.md) §6; "movement legality is defined once").
For each size `s` this gives the **anchor graph** `G_s`: anchors where an `s×s` footprint fits, joined by legal
steps, with their terrain costs.

### 6.1 Connectivity (hard)

For every size `s ≤ max_footprint`: every deploy zone reaches every other deploy zone and every objective
site. A map that fails this is never returned.

### 6.2 Routes and chokes

Max-flow alone isn't the right "number of paths": on an open field a 9-cell-wide front has 9 node-disjoint
paths, but it is one route. So the generator measures two different things:

- **Front width (min cut).** Max-flow with unit vertex capacities between the two deploy zones in `G_1`. By
  Menger's theorem it equals the number of cells you must block to cut the armies apart, i.e. the width of the
  **narrowest cross-section** of the whole map. The min-cut cells are the map's tightest chokes.
- **Distinct routes.** Iterative penalised shortest paths: take the cheapest path in `G_s`, add a penalty to
  every anchor within `route_separation` cells of it (3 by default), repeat. Count the paths whose cost is
  within `route_slack` (default +50 %) of the first. Each counted path is a separate, reasonable way to the
  enemy.
- **Choke width per route:** the min cut restricted to that route's corridor.

The preset sets `min_routes` (for 1x1), `min_routes_large` (for `max_footprint`, usually ≥ 1), and the allowed
range of choke widths.

### 6.3 Fairness

For each pair of opposing sides and each unit size, using real movement cost (Dijkstra from the deploy zone):

| Metric | Meaning |
|--------|---------|
| Contact cost | Cheapest cost from one deploy zone to the other. |
| Objective cost | Cheapest cost from each deploy zone to each objective site. |
| Contact turns | Contact cost ÷ the typical move budget (`move 5` → 10): how many turns until the armies meet. |
| Exposure | Cells of a deploy zone visible from the opposing zone for height-1 units (`LineOfSight`). How safe deploying is from enemy guns. |

With exact symmetry all spreads are 0 by construction; the checks still run, as a guard. Without it (3 FFA,
asymmetry swaps) the spread between sides must be ≤ `fairness_tolerance` (default 2 cost units = one
orthogonal step) for costs and ≤ 10 % for exposure. **Proposed.**

### 6.4 Shape

| Metric | Use |
|--------|-----|
| Open / rough / blocking share | Preset ranges (*open*: ≥ 80 % open; *chokepoints*: ≥ 15 % blocking). |
| Longest clear sightline across the middle | Gunline-friendly maps (*open*) vs brawler maps (*ruins*). |
| LOS blockers per 10×10 area, by height | Low walls stop 1x1 shooters but not 2x2 ([attacks-and-damage.md](attacks-and-damage.md) §3), so their mix decides which units dominate. |
| Contact turns | Each preset has a range (e.g. 2–4): too short is a coin flip, too long is boring. |

### 6.5 Objectives

Every objective site is passable, reachable by every size, and its control ring (radius 1,
[objectives-and-victory.md](objectives-and-victory.md) §3.1) isn't mostly walls. Fairness to each site is
checked as above.

### 6.6 Deployment capacity

Each alliance's deploy zone can hold its armies: its passable cells are at least 150 % of the alliance's
`deploy_area`, and the deployment packer (§3.2) fits a `max_footprint` square in it.

### 6.7 Worked metrics

These measurements are from a throwaway prototype of the checks (before the odd sizes of §3.3), on 20×12 versions of the preset sketches in §9
(1x1 and 2x2 probes; the 2-column deploy zones are too shallow for a 3x3, which §5.1 already forbids):

| Preset | Contact cost 1x1 / 2x2 | Front width (min cut) | Open / rough / blocking |
|--------|------------------------|-----------------------|-------------------------|
| open | 34 / 36 | 9 | 91 / 6 / 3 % |
| chokepoints | 35 / **54** | 4 | 82 / 4 / 13 % |
| centre | 35 / 40 | 8 | 78 / 16 / 7 % |
| king of the hill | 34 / 36 (objective: 16 from both sides) | 8 | 92 / 3 / 5 % |
| river | 34 / 40 | 5 | 88 / 5 / 8 % |
| flanks | 34 / 40 | 6 | 77 / 2 / 22 % |

They show why the metrics are separate: *open* has the widest front but only one "route" in the
everyday sense, and *chokepoints* makes 2x2 units pay 54 instead of 35 because they can't use the 1-wide gaps.

---

## 7. Repair, reroll, fallback

When a check fails, the generator fixes the map instead of throwing it away. Repairs are orbit writes, so
they keep symmetry. The checks run, and their repairs apply, in this fixed order:

| Failed check | Repair |
|--------------|--------|
| Connectivity for size `s` | **Carve**: cheapest path in a "carve graph" where obstacles are passable at a high cost; turn its obstacles into `open` with an `s`-wide brush. |
| Deploy capacity | **Deepen** both zones by one column. |
| Too few routes | **Add lane**: carve a new lane through the region farthest from existing routes. |
| Too many routes (`max_routes`, e.g. *flanks*) | **Thicken** at the extra route's narrowest cut. |
| Choke too narrow | **Widen**: open the min-cut cells (and their neighbours, to the needed width). |
| Choke too wide / too few blockers | **Thicken**: grow obstacles from the min-cut cells' `free` neighbours. |
| Front too narrow (`min_front_width`) | **Widen** the min-cut cells. |
| Shape ratio out of range | **Re-threshold** the noise for `free` cells. |
| Objective not reachable by a size | **Carve** to it. |
| Contact turns out of range | None: **reroll**. |
| Fairness spread over tolerance | None in milestone 9 (exact symmetry makes it a guard): **reroll**. *Future* (3 FFA, asymmetry swaps): move the off-axis slot one step; undo the last swaps. |

Each round runs the repairs of every failed check in the table's order, then measures again. After
`max_repair_rounds` (default 4) the generator **rerolls** with the next attempt number (`MapGenRandom` seed =
hash(seed, attempt)). After `max_attempts` (default 8) it returns the preset's **fallback map**: the preset's own
*skeleton* (frame, blueprint and lanes, every other cell open), which is connected and symmetric by construction.
A generation never fails, and the metrics record which path it took (repairs, attempts, fallback), so presets that
often need repairs or fallbacks show up in tuning.

---

## 8. Presets as data

```
MapGenPreset (Resource)            # data/mapgen/presets/<id>.tres; class in sim/mapgen/
  id, display_name, description
  size_classes: allowed size classes (§3.3)
  symmetry: POINT | MIRROR
  deploy_depth: int                # raised to at least max_footprint
  lanes (MapGenLanes):
    count: Vector2i (min, max)
    width_extra: int               # added to max_footprint
    wiggle: int                    # 0 = straight
    target: OPPOSITE               # CENTRE | OBJECTIVES: Future
    rough_allowed, narrow_lanes_ok: bool
  chokes (MapGenChokes):
    per_lane: int                  # extra choke lines per lane
    width: Vector2i (min, max)     # gap width, also for barrier crossings
    keep_big_route: bool           # the middle lane's gaps are ≥ max_footprint
  keep_open: Array[MapGenAreaRule] # rectangles in ‰ of the map size
  barriers: Array[MapGenAreaRule]
  objectives: Array[MapGenObjectiveSlot] # CENTRE | FLANK | PER_LANE, role
  fill_weights: terrain role → percent of free cells (the rest is open)
  noise_lattice, smoothing_rounds: int
  features: Array[MapGenFeature]   # stamp + count range
  constraints (MapGenConstraints): # §6
    min_routes, min_routes_large, max_routes, choke_width range, min_front_width,
    open/rough/blocking ranges, contact_turns range, max_sightline,
    fairness_tolerance, route_separation, route_slack_pct
  max_repair_rounds, max_attempts
```

The fallback map is the preset's skeleton (§7), so a preset needs no hand-made map. *Future*: `asymmetry_swaps`
(§4.3), more symmetries and lane targets.

A preset only lists non-default values, like unit defs. Presets could later take a `parent` for variants
(*river (fords)*), using the same inheritance the unit defs have.

---

## 9. The presets

Sketches are 20×12 (illustrations from before the odd sizes of §3.3), two sides, generated with the orbit rule. Legend as in the other docs (`.` open, `,` rough,
`~` water, `w` low wall, `W` high wall), plus `1`/`2` deploy zones, `*` objective site, `=` bridge (§9.5).

### 9.1 Open

Few, scattered obstacles; a wide front; long sightlines. Favours shooters and fast units.
Lanes: none carved (the whole map is a lane). Objectives: `CENTRE` and a `FLANK` pair. Constraints: front width
≥ 8, blocking ≤ 8 %.

```
11................22
11...,,.....w.....22
11.......w,.......22
11..w..........,..22
11......,,.W...,..22
11................22
11................22
11..,...W.,,......22
11..,..........w..22
11.......,w.......22
11.....w.....,,...22
11................22
```

### 9.2 Chokepoints

Barrier lines across the map (two full-height `barrier` bands) with 3 gaps per line where the 3 lanes cross them
(§5.3): gaps 1–2 wide, the middle lane's at least `max_footprint`. 1x1 units have three ways through, big units
one. Objectives: `CENTRE` and a `FLANK` pair. Constraints: routes ≥ 3 for 1x1, ≥ 1 for `max_footprint`, choke width
1–2, blocking ≥ 12 %.

```
11..,.WW....WW....22
11......,.........22
11..........WW....22
11..,.WW....WW.,..22
11....WW....WW....22
11....WW,.........22
11.........,WW....22
11....WW....WW....22
11..,.WW....WW.,..22
11....WW..........22
11.........,......22
11....WW....WW.,..22
```

### 9.3 Centre (*Future*)

A large open middle (`keep_open`), approached through rough edges and low-wall cover. Lanes converge on the
centre. The fight happens in the middle; flanking along the edges is slow (rough).

```
11....,,,,,,,,....22
11..W.,,,,,,,,.W..22
11..W..........W..22
11......w..w......22
11...,..w..w..,...22
11...,............22
11............,...22
11...,..w..w..,...22
11......w..w......22
11..W..........W..22
11..W.,,,,,,,,.W..22
11....,,,,,,,,....22
```

### 9.4 King of the hill (*Future*)

One objective site at the exact centre (its own image under the symmetry), ringed by low walls with four
entrances (N, S, W, E). Equal cost from both sides (16 in the sketch, for 1x1 and 2x2). The low-wall ring
blocks sight for 1x1 shooters but not for 2x2 and larger, so big units can fire into the hill from outside.
There is no raised ground: the client can show the site as a hill mound, as a cosmetic (§13).

```
11................22
11..,..........,..22
11.....,....,.....22
11.....ww..ww.....22
11.....w....w.....22
11.......**.......22
11.......**.......22
11.....w....w.....22
11.....ww..ww.....22
11.....,....,.....22
11..,..........,..22
11................22
```

### 9.5 River (*Future*)

`MIRROR` symmetry. A water band through the middle (`barrier`), crossed by 2–3 crossings: bridges (open,
1–2 wide) and fords (rough, slow). Flyers cross anywhere but can't land in the water. Needs a `bridge`
terrain type (passable, ×1, height 0) so the client can draw a bridge; it plays like `open`. **Proposed.**

```
11.......~~.......22
11..,....~~....,..22
11.......==.......22
11..w....==....w..22
11.......~~.......22
11...,..,~~,..,...22
11.......,,.......22
11.......,,.......22
11..w....~~....w..22
11.......~~.......22
11.....,.==.,.....22
11.......~~.......22
```

### 9.6 Flanks

A blocked centre (high walls, `barrier`), two lanes along the edges. Splitting the army is the decision.
Objectives: one per lane (`PER_LANE`). Constraints: exactly 2 routes, each ≥ `max_footprint` + 1 wide.

```
11................22
11...,.......,....22
11................22
11....WWWWWWWW....22
11...wWWWWWWWWw...22
11....WWWWWWWW....22
11....WWWWWWWW....22
11...wWWWWWWWWw...22
11....WWWWWWWW....22
11................22
11....,.......,...22
11................22
```

### 9.7 More presets (later)

| Preset | Idea |
|--------|------|
| **Ruins** | Dense high obstacles, many narrow lanes, short sightlines: a brawler map. |
| **Crossroads** | 4 FFA (`ROT4`): a central objective, four lanes, one per corner. |
| **Three points** | Objectives on each lane's midpoint (`PER_LANE`): split control. |
| **Gauntlet** | One long lane with side pockets: for future attacker/defender scenarios. |

---

## 10. Determinism and testing

- Iterate cells row-major, orbits by representative index, lanes by index, directions in the
  [combat-map.md](combat-map.md) §2 order. Sort `StringName`s by `String`.
- Every random choice goes through `MapGenRandom`; nothing reads `Time`, `OS` or global RNG.

Tests (`godot_files/tests/sim/mapgen/`):

| Test | Checks |
|------|--------|
| Golden seeds | 3 seeds per preset produce the exact pinned ASCII. A change here means bumping `GENERATOR_VERSION`. |
| Property sweep | 200 seeds per preset × each side layout: every hard constraint holds (§6.1, routes, choke widths, capacity), the result validates and builds a `BattleState` with `BattleFactory`. |
| Symmetry | For symmetric groups, `cell == image(cell)` for every cell's terrain, zones and sites. |
| Determinism | Same request twice → identical map; different attempt numbers → different maps. |
| Repairs | Hand-built broken blueprints (a sealed wall, a 1-wide gap with `max_footprint` 3) are repaired, not rerolled. |
| Metrics | Hand-made ASCII maps with known min cut, route count and costs (the §9 sketches are fixtures). |

A tool script (`tools/mapgen_preview.gd`) prints maps and metrics for a preset and seed range, and a debug
scene shows a generated map in 3D with lanes, min-cut cells and objective sites as overlays.

---

## 11. Performance

The largest map is 24×16 = 384 cells. Max-flow on that graph, a few Dijkstras per unit size, and the route
search are expected to take a few milliseconds each in GDScript; a full attempt should stay under ~20 ms,
so even 8 attempts stay far below a second. Generation runs once per battle, on the server.

---

## 12. Later: battles from the adventure map

- **Biome** from the tile's terrain (§5.5), and **preset weights** from it: a river tile makes *river* likely,
  a ruined city makes *ruins* likely, open plains make *open* and *centre* likely.
- **Battle sites:** towns, bridges and forts as hand-made maps or stamps with asymmetric roles
  (attacker/defender), replacing symmetry with role-based fairness.
- **Deployment step:** players place their stacks inside their zone before round 1 (async-friendly: placements
  are submitted like orders, hidden until all sides submit).

---

## 13. Open questions

(Settled in milestone 9: `POINT` is the 1v1 default, `MIRROR` selectable per preset; odd map sizes and the 150 %
capacity margin (§3.3, §6.6); slots belong to alliances (§4.2); generated objective sites are one tile with a
reserved area (§5.2); the fallback is the preset's skeleton (§7).)

- **Raised ground for *king of the hill*.** Today there is no walkable height. Should the hill give a real rule
  (e.g. units on it count as +1 height for line of sight), or stay a plain objective with a cosmetic mound?
- **Preset per battle:** chosen by the attacker, by the defender, from the tile (§12), or random from a pool?
- Fairness tolerance of 2 cost units for non-symmetric layouts (§6.3). **Proposed.**
- Should players see the preset name before the battle (and could they pick their army knowing it)?
- `bridge` terrain type for the *river* preset (§9.5). **Proposed.**
- 3 FFA fairness: is a measured (not exact) fairness acceptable for ranked play, or are 3-side battles
  casual-only?
