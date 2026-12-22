# M16 Strategic Map Generator: Design and Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Generate random adventure maps from JSON templates, built from shared object definitions, saved in a compact file, and shown in a preview with a tile view and a global (region graph) view.

**Architecture:** Pure sim code in `sim/adventure/` (map model, search, validator, codec, generator) over data classes in `sim/data/adventure/`. The generator is a list of small steps on a context; its output, an immutable `AdventureMapDef`, is measured and checked **by code that only reads the finished map**, so hand-made maps use the same checks. The client preview (`client/adventure/`) reads an `AdventureMapDef` and reuses the camera rig, ground plane and tap code.

**Tech stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1, Compatibility renderer.

**Spec:** the Design section below. Task 1 moves it into `docs/strategic design/`. Copy this file to `docs/superpowers/plans/2026-12-22-m16-strategic-map-generator.md` in Task 1.

## Context

The strategic layer has design drafts and no code. Armies, sieges, economy and fog all need a real map first. `adventure-map.md` already fixes the structure (Region → Territory → one Node, a declared graph the tiles must match), but nothing defines map objects, sizes, templates or a map file. M16 supplies those four and a way to look at the result. Nothing in M16 executes game rules: there is no match state, army or day yet.

## Decisions

### Yours (Q&A, 2026-12-22)

| Topic | Decision |
|---|---|
| Preview | Flat 3D plane with markers on the existing camera rig; Tiles / Global toggle; drawn placeholder icons |
| Fairness | Organic shapes; same specification for every start region; measured, reroll if the spread is too large |
| Objects | Define, place, inspect. No effect executes in M16 |
| Territory | Large: ~220 walkable tiles and 8-10 objects (guards included) per control node |
| Region | 1 city + 3-5 control nodes by default; templates can override |
| Borders | Inside a region mostly open, ridges between unlinked pairs; regions walled off except at crossings |
| Contact | Hostile player armies fight in the **same territory**; neutral guards trigger on adjacent tiles |
| Resource sites | Claimed by an army's visit, **or** by paying gold and manpower when unguarded and you own the node |
| Guards | A strength number, plus an optional fixed stack list |
| Templates | JSON with rough region positions; shipped by us now, players later, so validation is strict with exact messages |
| Map file | Compressed container with a versioned dictionary inside |
| Players | 2-4 shipped and tested; no 4-player limit in the formats |

### Mine (tell me if any is wrong)

- **Map size is computed from the template** (sum of territory targets ÷ 70 % walkable, side rounded to the nearest 8 tiles): 3 regions → 72², 7 → 112², 9 → 128². Your proportions therefore always hold.
- **Player count is the number of `start` regions** in a template, so there is no separate field.
- **Map definition and match state are separate.** Owners, taken pickups and beaten guards will be a small future save; the map file is written once.
- **Object definitions, themes and content profiles are `.tres`**, like all other rules data. Only templates are JSON; they refer to the rest by id.
- **Buildings with passive effects are claimed like resource sites** (one rule for both). **Proposed.**
- **Diagonal steps between two blocked tiles are allowed** on the adventure map, matching `adventure-map.md` §7, where a diagonal touch counts as a link.
- **A generation can fail.** Battle maps have a fallback; here a failing template returns an error naming the check, because the host can pick another seed. A map that is valid but not fair enough is still returned, flagged.
- **Tests first** for all sim code, the inspector, graph model and job. Look and layout are checked with screenshots.
- Branch `m16-strategic-map-generator`, one commit per task.

## Issues to settle (none blocks M16)

1. **Swapping territories.** With same-territory contact, two hostile armies can cross a border in opposite directions at the same time point and never share a territory. Proposed: that also counts as contact. Task 1 writes it as **Proposed**.
2. **`map-turns-and-orders.md` §4.1 (time within the day)** was removed in commit 7226c9f, but §4.2 and the worked example still rely on step-finish times. I will leave it out and list it under *Open questions*; say so if you want it restored.
3. **A hero's daily movement** isn't defined. Territory size assumed ~12 grass tiles a day. If `armies.md` picks something else, tune `worldgen_tuning.tres`.
4. **Generation speed is unmeasured.** Target: mean ≤ 5 s for 128² on your PC. Task 11 measures it. It runs off the main thread in the preview either way.
5. **Object numbers** (income, claim cost, value) are placeholders until `resources-and-economy.md` exists.

## Resources needed from you

Nothing now. Later, to replace placeholders: 19 square icons (128×128 PNG, transparent), one per object id in Design §1 plus `guard`, dropped into the `icon` field of the marker theme. Terrain textures and Meshy models for the city and control node belong to the real 3D map milestone.

---

## Design

### 1. Objects

`MapObjectDef` is one class composed of blocks, so a new object is data and a new effect kind is one small class:

- **Two effect bases**, so a wrong slot is impossible: `PassiveEffect` (works for the owner) and `VisitEffect` (fires on contact), both under `MapObjectEffect` (`describe()`, `validate(resource_ids)`).
- Passive: `DailyIncomeEffect`, `IncomeBonusEffect`, `VisionEffect`. Visit: `GrantResourceEffect`, `GrantExperienceEffect`, `OpenScreenEffect`.
- Footprint tiles of everything except pickups are solid. The `entrance` offset is the visit tile.

| id | Category | Size | Entrance | Value | Claim cost | Effect |
|---|---|---|---|---|---|---|
| `city` | CITY | 3×3 | (1,3) | 0 | - | screen `city` |
| `control_node` | CONTROL_NODE | 2×2 | (0,2) | 0 | - | screen `control_node` |
| `gold_mine` | SITE | 2×1 | (1,1) | 1500 | 1000 gold, 20 manpower | 500 gold/day |
| `ironworks` | SITE | 2×1 | (1,1) | 1000 | 500 gold, 10 manpower | 2 metals/day |
| `quarry` | SITE | 2×1 | (1,1) | 1000 | 500 gold, 10 manpower | 2 materials/day |
| `farm` | SITE | 2×1 | (0,1) | 700 | 400 gold, 5 manpower | 10 food/day |
| `village` | SITE | 2×1 | (0,1) | 900 | 800 gold, 5 manpower | 5 manpower/day |
| `watchtower` | BUILDING | 1×1 | (0,1) | 500 | 300 gold, 5 manpower | vision radius 8 |
| `storehouse` | BUILDING | 2×1 | (0,1) | 800 | 500 gold, 5 manpower | +25 % income of the territory's sites |
| `market` | BUILDING | 2×2 | (0,2) | 600 | - | screen `market` |
| `mercenary_camp` | BUILDING | 2×1 | (0,1) | 900 | - | screen `mercenary_camp` |
| `training_ground` | BUILDING | 2×1 | (1,1) | 800 | - | 500 experience, once per hero |
| `pile_gold` / `_metals` / `_materials` / `_food` / `_manpower` | PICKUP | 1×1 | (0,0) | 300 | - | 500 / 5 / 5 / 20 / 10, consumed |
| `treasure_chest` | PICKUP | 1×1 | (0,0) | 1000 | - | 1000 gold, consumed |

Guards are not objects: `AdventureGuard` has a tile, a strength, optional stacks, and what it guards. Objects and guards share one id sequence.

### 2. Terrain, themes, content

- **Terrain** (`move_cost`; 0 = impassable): road 1; grass, sand, dirt 2; rough, forest, snow 3; swamp 4; water, mountain 0. `battle_preset`: `open` for road, grass, sand, dirt and snow; `chokepoints` for rough and swamp; `flanks` for forest.
- **Themes** (base; patches as % of open tiles; ridge mix):

| Theme | Base | Patches | Ridge |
|---|---|---|---|
| grassland | grass | rough 8, forest 14 | mountain 70, water 30 |
| badlands | dirt | rough 25 | mountain 100 |
| desert | sand | rough 12 | mountain 80, water 20 |
| marsh | grass | swamp 25, forest 10 | mountain 30, water 70 |
| snowfield | snow | forest 15 | mountain 100 |

- **Content profiles** (counts per territory; guarded = % of the territory's non-node objects):

| Profile | Control node: sites / buildings / pickups / guarded | City: sites / buildings / pickups / guarded | City always has |
|---|---|---|---|
| home | 2 / 1-2 / 3 / 25 % | 3-4 / 2 / 4 / 25 % | gold_mine, farm |
| standard | 2 / 2 / 3 / 30 % | 4 / 3 / 5 / 30 % | gold_mine |
| rich | 2-3 / 2 / 4 / 40 % | 4-5 / 3 / 6 / 40 % | gold_mine |

### 3. Template

```json
{
  "format": 1,
  "id": "border_duel",
  "name": "Border Duel",
  "description": "Two homelands and a contested middle.",
  "regions": [
    {"id": "west", "name": "Westmark", "at": [15, 50], "start": 1, "cities": 1, "nodes": 4,
     "theme": "grassland", "content": "home", "guard": 1},
    {"id": "middle", "name": "The Scar", "at": [50, 50], "cities": 1, "nodes": [3, 5],
     "theme": "badlands", "content": "rich", "guard": 3},
    {"id": "east", "name": "Eastmark", "at": [85, 50], "start": 2, "cities": 1, "nodes": 4,
     "theme": "grassland", "content": "home", "guard": 1}
  ],
  "connections": [
    {"from": "west", "to": "middle", "crossings": 2, "guard": 3},
    {"from": "middle", "to": "east", "crossings": 2, "guard": 3}
  ]
}
```

- `at`: percent of the map. `nodes`: a number or `[min, max]`. `crossings`: 1-2. `guard`: 0-5. Unknown keys are errors, which catches typos.
- Rules: unique ids; starts are exactly 1..N with N ≥ 2; one connection per region pair; the connection graph is connected; every region has ≥ 1 node or city; ≤ 254 territories; theme and content ids exist.
- **Start regions must match** in cities, nodes, content, guard and their theme's base `move_cost`. Their node and content counts are rolled once and shared.
- Ships: `border_duel` (2 players, 3 regions), `three_crowns` (3 players: centre, 3 homes, 3 between; 7 regions), `four_corners` (4 players, 3×3 grid; 9 regions).

### 4. Generation

```
Layout → Regions → Territories → Borders → Nodes → Roads → Obstacles → Terrain → Objects → Guards
      → build AdventureMapDef → hard checks → fairness → accept | next attempt (max 8) | best so far
```

| Step | What it does |
|---|---|
| Layout | Rolls node counts, computes the size, applies one of the 8 rotations/mirrors to every `at`, jitters by ±4 % |
| Regions | `BalancedGrowth` from the region seats, targets proportional to region size. Connected regions must touch, else the attempt fails |
| Territories | Seats by farthest-point sampling inside the region, then the same `BalancedGrowth` (targets 220 / 330). The city takes the seat nearest the region's centre |
| Borders | Chooses links, blocks the ridges, stamps crossings (below) |
| Nodes | Puts each node on its territory's most interior spot where the *ring rule* holds |
| Roads | Cheapest paths joining each region's nodes by a spanning tree of open links, plus through every crossing |
| Obstacles | Blocks the highest-noise tiles until each territory has its target walkable count. Never on or beside roads, nodes, crossings, or within 2 tiles of an open border. Unreachable pockets are filled |
| Terrain | Paints base, patches (exact percentages by sorted noise) and ridge terrain per region theme |
| Objects | Rolls the content profile, places each object where the ring rule holds: best of 12 random spots by distance to other objects |
| Guards | One per crossing, on the corridor centre: strength 200 × level. Then `guarded` % of objects, most valuable first, on a tile beside the visit tile and ≥ 2 tiles from any road or node entrance: strength level × (100 + value / 10). Level 0 places none |

- **Balanced growth:** repeatedly pick the seed with the lowest `claimed × 1000 / target` (ties: lowest index) that still has a frontier; claim its cheapest frontier tile (path cost + 10 + noise / 64); push its unclaimed 4-neighbours. Every area is connected, and shares match their targets.
- **Links inside a region:** pairs touching along ≥ 5 tiles are candidates. A random spanning tree is always linked; each other candidate is linked with 70 % chance.
- **Ridges:** for each unlinked touching pair, every tile that 8-touches the other side is blocked (one side inside a region, both sides between regions). Blocked tiles belong to no territory. Each territory keeps only the part connected to its seat.
- **Crossing stamp:** a straight corridor 3 wide and 6 long, 3 tiles in each territory, with a wall tile on both flanks of its middle 4 rows. Legal only where the stamp grown by 1 lies in the two territories with the right one on each end (the middle 2 rows may be mixed and are reassigned), and both ends still reach their seats. The first is a random legal spot; a second is the farthest legal spot with another territory pair. The guard on the centre tile touches all 3 lanes, so nobody slips past.
- **Ring rule:** an object's footprint and the ring around it are walkable, unoccupied and off-road (the ring may contain road). Placing a solid object can then never cut a territory in two.

**Fairness**, per start region: travel cost to its 3 nearest control nodes, to its nearest crossing, and to the nearest other start; walkable tiles; total object value. Spread = (max − min) × 100 / max. Tolerances: travel 25 %, tiles 15 %, value 0 %.

### 5. Map file (`.mwmap`)

`"MWAM"` | container version u16 | body size u32 | SHA-256 of the payload (32 bytes) | payload = Zstd of the JSON body.

Body = `AdventureMapDef.to_dict()`: `v`, name, size, terrain palette (ids), terrain and territory layers (one byte per tile, base64), regions, territories, links, objects, guards, provenance (template, seed as a **string**, generator version, attempt). Content is referenced by id, never by index into a catalog. The checksum is tested before decompressing, and body size is capped at 4 MiB. Budget: ≤ 32 KB for 128².

---

## Global Constraints

- `sim/` classes extend `RefCounted` or `Resource`; no `Time`, `OS`, physics, or floats in generation. Randomness only through `MapGenRandom(seed, attempt)`.
- Iterate tiles row-major, everything else by index or `String`-sorted id; directions in `GridMath.DIRECTIONS` order.
- Step cost = `GridMath.step_base_cost(dir)` × the destination's `move_cost`. `AdventureTravel` is the only place that decides what can be entered.
- Expected failures are values (`SimResult`, `PackedStringArray`); `push_error` only for programming errors.
- Leak traps (CLAUDE.md): no own `class_name` inside instance methods; bare `new()` in static constructors; untyped `Array` of sim objects in Node scripts; acyclic script references.
- Client: touch controls ≥ 52 px, nothing hover-only, Compatibility renderer. Budget ≤ 60 draw calls for a 128² map.
- `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`. Run `& $g --headless --path godot_files --import` after new `class_name` scripts or data files.
- **Every task's cycle:** write the listed tests → run with `-gselect=<file>` and see them fail → implement → pass → full suite (check the test count, no "leaked" lines) → commit `m16: <summary>`.

## Review Focus

1. **Leaving the preview, or pressing Generate again, while a map is generating:** no crash, no late result on a freed scene. `test_leaving_while_generating_is_safe`, `test_second_generate_is_ignored_while_busy` (Task 14).
2. **A truncated, corrupted, foreign or newer map file:** an error message, never a crash. `test_decode_rejects_bad_files` (Task 6).
3. **A saved map naming content that was renamed or removed:** opening it reports the missing id. `test_unknown_content_ids_are_reported` (Task 5).
4. **A valid template that can't be laid out** (e.g. connected regions at opposite corners): fails after `max_attempts` with the reason; never hangs. `test_unrealisable_template_fails_with_a_reason` (Task 11).
5. **64-bit seeds (0, −1, max int64):** generate deterministically and survive save and load exactly. `test_extreme_seeds` (Task 11), `test_seed_round_trips_exactly` (Task 6).

## File Structure

```
sim/core/        map_gen_random.gd, int_noise.gd (moved from sim/mapgen/), json_reader.gd
sim/data/adventure/   adventure_terrain_def, game_resource_def, map_object_def, region_theme_def,
                      territory_content_def, region_content_def, world_gen_tuning
  effects/       map_object_effect, passive_effect, visit_effect + the 6 effects
sim/adventure/   adventure_rules.gd (registry of all adventure content)
  map/           adventure_map_def, adventure_region, adventure_territory, territory_link, adventure_object,
                 adventure_guard, guard_stack, adventure_map_ascii, adventure_map_codec, adventure_map_file
  travel/        tile_search, tile_field, adventure_travel, adventure_map_graph, adventure_map_validator
  template/      world_template, region_spec, connection_spec, world_template_parser, world_template_library
  gen/           world_generator, world_gen_request, generated_world, world_gen_context, balanced_growth,
                 crossing_stamp, site_finder, steps/ (10), checks/, world_measurer, world_metrics
data/adventure/  terrain/, resources/, objects/, themes/, contents/, templates/*.json, worldgen_tuning.tres
client/adventure/  map_preview.tscn + .gd, map_overlay_view + map_overlay.gdshader, map_marker_view,
                   map_marker_theme (.gd/.tres), map_graph_model, map_graph_view, map_inspector,
                   map_preview_hud, world_gen_job, terrain_palette.tres, adventure_camera.tres
tools/           worldgen_preview.gd, map_preview_capture.gd
tests/           sim/adventure/…, client/adventure/…, helpers/adventure_map_builder.gd
```

**Reused as is:** `MapGenRandom`, `IntNoise`, `MinHeap`, `GridMath`, `SimResult`, `SimCodec`, `ContentIndex`, `CameraRig` + `CameraInputs`, `TapDetector`, `RenderOrder`, `TerrainPalette`, `battle_lighting.tscn`. **Not shared with the battle generator:** its canvas, steps and repairs, which are built around symmetry orbits.

---

### Task 1: Design docs

**Files:** create `docs/strategic design/strategic-map-generation.md` and `items-and-map-sites.md`; modify `adventure-map.md`, `map-turns-and-orders.md`, `strategic-overview.md`, `README.md` (same folder); copy this plan to `docs/superpowers/plans/`.

- [ ] **strategic-map-generation.md** (Draft): Design §2 (themes, content), §3, §4 and fairness. **items-and-map-sites.md** (Draft): Design §1, the claim rule, guard data; artifacts stay *Planned*.
- [ ] **adventure-map.md:** §2 add the proportions and derived sizes; §4 open borders vs ridges; §5 sites are claimed, not flagged only by visiting; §8 maps are `.mwmap` files instead of `.tres`; settle the answered open questions.
- [ ] **map-turns-and-orders.md:** §4.3 "region" → "territory"; rewrite its bullets, §4.4 and the §8 example for same-territory contact; add the swap rule as **Proposed**; §2.1 add the order "Claim a site (gold and manpower)", phase 2a; §4.5 wording; list the missing §4.1 under *Open questions*.
- [ ] **strategic-overview.md:** pillar 1 and glossary: land follows the node, sites are claimed separately. Update the status tables in both files.
- [ ] Commit.

### Task 2: Shared core

**Files:** `git mv` `map_gen_random.gd` and `int_noise.gd` (with `.uid`) to `sim/core/`; create `sim/core/json_reader.gd`, `sim/adventure/travel/tile_search.gd`, `tile_field.gd`; tests `tests/sim/core/test_json_reader.gd`, `tests/sim/adventure/test_tile_search.gd`, extend `test_map_primitives.gd`.

**Produces:**
- `IntNoise.field(...)`: same signature and output, but each lattice corner is hashed once (today it hashes 4 corners per tile, too slow at 128²).
- `JsonReader.parse(text) -> SimResult` (root reader); `string_field(key, default = null)`, `int_field(key, min, max, default = null)`, `range_field(key, min, max) -> Vector2i`, `point_field(key, min, max) -> Vector2i`, `objects(key) -> Array[JsonReader]`, `finish()` (reports unread keys), `errors()` (shared by all child readers).
- `TileSearch.run(size: Vector2i, enter_cost: PackedInt32Array, sources: PackedInt32Array) -> TileField`: multi-source Dijkstra; `enter_cost` 0 = can't enter. Use a bucket queue (costs are small integers), FIFO within a bucket.
- `TileField`: `cost` (−1 = unreached), `source`, `parent` (`PackedInt32Array`), `cost_at(cell)`, `path_to(cell) -> Array[Vector2i]`.

- [ ] **Tests**

```gdscript
func test_noise_field_equals_value_per_cell()      # seeds 0, -1, 7; 33x21, lattice 5, 2 octaves, weights 2:1
func test_int_field_reports_path_and_range()       # "regions[1].guard: expected an integer from 0 to 5"
func test_point_field_message()                    # "regions[2].at: expected 2 integers from 0 to 100"
func test_unknown_key_is_reported()                # "regions[0]: unknown key 'gaurd'"
func test_bad_json_reports_the_line()              # error text contains "line 3"
func test_range_field_accepts_number_or_pair()     # 4 -> (4,4); [3,5] -> (3,5); [5,3] -> error
func test_strip_costs()                            # 5x1, enter cost 2: cost_at((4,0)) == 16
func test_diagonal_uses_three()                    # 2x2, cost 2: cost_at((1,1)) == 6
func test_matches_heap_dijkstra_on_random_grids()  # 20 grids of 20x20, costs 0-4, reference uses MinHeap
func test_nearest_source_wins_ties_by_order()      # 3x1, sources 0 and 2: source of tile 1 is index 0
```

- [ ] Implement, verify (battle golden maps unchanged), commit.

### Task 3: Adventure content

**Files:** `sim/data/adventure/**`, `sim/adventure/adventure_rules.gd`, `data/adventure/{terrain,resources,objects,themes,contents}/*.tres`, `worldgen_tuning.tres`; tests `tests/sim/adventure/test_map_object_def.gd`, `test_adventure_content.gd`.

**Produces:**
- `AdventureTerrainDef`: `id`, `display_name`, `passable`, `move_cost`, `battle_preset`; `enter_cost() -> int` (0 if impassable).
- `MapObjectDef`: `id`, `display_name`, `description`, `category` (`CITY, CONTROL_NODE, SITE, BUILDING, PICKUP`), `size`, `entrance`, `value`, `claim_cost: Dictionary[StringName, int]`, `passive: Array[PassiveEffect]`, `on_visit: Array[VisitEffect]`, `visit_limit` (`ALWAYS, ONCE_PER_HERO, CONSUMED`); `is_node()`, `is_solid()`, `footprint(anchor) -> Array[Vector2i]`, `entrance_cell(anchor) -> Vector2i`, `describe() -> PackedStringArray`, `validate(resource_ids) -> PackedStringArray`.
- `RegionThemeDef`: `id`, `base`, `patches`, `ridge`. `TerritoryContentDef`: `sites`, `buildings`, `pickups` (`Vector2i` ranges), `guarded_pct`, `required`. `RegionContentDef`: `id`, `node`, `city`.
- `WorldGenTuning`: every number in Design §4 (`node_tiles` 220, `city_tiles` 330, `open_pct` 70, `size_step` 8, `min_size` 48, `max_size` 192, `frame` 2, `jitter_pct` 4, `min_contact` 5, `link_pct` 70, `max_attempts` 8, tolerances, guard strengths).
- `AdventureRules.create(terrains, resources, objects, themes, contents, tuning, unit_ids) -> SimResult`, `load_default() -> AdventureRules`; `terrain(id)`, `resource(id)`, `object_def(id)`, `theme(id)`, `content(id)` (null if unknown), `objects_in(category) -> Array[MapObjectDef]` (id-sorted), `tuning`, `has_unit(id)`.

- [ ] **Tests**

```gdscript
func test_city_footprint_and_entrance()              # anchor (4,2): 9 cells; entrance (5,5)
func test_solid_entrance_must_touch_the_footprint()  # entrance inside or 2 away -> error
func test_pickup_entrance_is_its_own_tile()
func test_passive_object_needs_a_claim_cost()        # error names the object
func test_effect_with_unknown_resource_is_an_error() # "'gold_mine': unknown resource 'golld'"
func test_theme_percentages()                        # patches > 60 or ridge != 100 -> error
func test_shipped_content_loads()                    # load_default() not null; file name == id for every file
func test_shipped_objects_match_the_spec()           # the 18 ids of Design §1; gold_mine income 500, claim 1000/20
func test_battle_presets_exist()                     # every terrain's battle_preset is a shipped MapGenPreset id
```

- [ ] Implement, verify, commit.

### Task 4: Map model

**Files:** `sim/adventure/map/` model classes and `adventure_map_ascii.gd`; `tests/helpers/adventure_map_builder.gd`; test `tests/sim/adventure/test_adventure_map_def.gd`.

**Produces:**
- `AdventureMapDef`: `VERSION := 1`, `MAX_SIZE := 192`, `NO_TERRITORY := 255`; `name`, `size`, `terrain_ids`, `terrain`, `territory` (`PackedByteArray`), `regions`, `territories`, `links`, `objects`, `guards`, `template_id`, `seed`, `generator_version`, `attempt`; `index(cell)`, `in_bounds(cell)`, `terrain_id_at(cell)`, `territory_at(cell) -> int`, `object(id)`, `object_at(cell, rules)`, `guard_at(cell)`, `node_of(territory) -> AdventureObject`; `to_dict()`, `static from_dict(d) -> SimResult`.
- `AdventureRegion`: `id`, `name`, `theme`, `content`, `guard_level`, `start_slot` (0 = none). `AdventureTerritory`: `region: int`, `node_id: int`.
- `TerritoryLink`: `a < b`, `kind` (`OPEN, CROSSING`), `cells` (corridor), `guard_id`. `AdventureObject`: `id`, `def_id`, `anchor`, `territory`.
- `AdventureGuard`: `id`, `cell`, `strength`, `stacks: Array[GuardStack]` (`unit_id`, `count`), `object_id` (0 for a crossing guard).
- `AdventureMapAscii.feature_rows(map, rules)` (README legend; land is `.`) and `territory_rows(map)` (`A`..`Z`, `a`..`z`, blocked `^`).
- `AdventureMapBuilder` (tests): `.features(rows)`, `.territories(rows)`, `.region(id, letters, start := 0)`, `.object(def_id, anchor)`, `.guard(cell, strength)`, `.link(a, b, kind := OPEN)`, `.build()`; `static doc_example()` = the 24×12 map of `adventure-map.md` §7 with two changes: the `$v` site is a `gold_mine` at (16,2), and the exit to R1 at (22-23, 9) is walled, because R1 isn't on the map; `static crossing_example()` = two one-territory regions joined by one guarded 3-wide corridor.

- [ ] **Tests:** `test_doc_example_lookups` (tile (13,3) is in B; B's node is a `city` with entrance (14,6)); `test_dict_round_trip_through_json` (stringify → parse → `from_dict` → equal `to_dict`); `test_from_dict_rejects_other_versions_and_layer_sizes`; `test_ascii_shows_the_doc_example`.
- [ ] Implement, verify, commit.

### Task 5: Travel and validation

**Files:** `sim/adventure/travel/adventure_travel.gd`, `adventure_map_graph.gd`, `adventure_map_validator.gd`; test `tests/sim/adventure/test_adventure_map_validator.gd`.

**Produces:**
- `AdventureTravel.enter_costs(map, rules, avoid_guards := false) -> PackedInt32Array`: terrain cost, 0 on solid footprints, and 0 on every tile next to a guard when `avoid_guards`.
- `AdventureMapGraph.touching_pairs(map, rules) -> Array[Vector2i]`: sorted `(a, b)` territory pairs with 8-touching passable tiles.
- `AdventureMapValidator.validate(map, rules) -> PackedStringArray`: known content ids; footprints in bounds, not overlapping, inside their territory; every passable tile in exactly one territory; territories connected; exactly one node each; declared links == touching pairs; every entrance and visit tile reachable from the first node.

- [ ] **Tests** (each breaks the doc example one way and expects one message)

```gdscript
func test_doc_example_is_valid()
func test_diagonal_gap_is_an_undeclared_link()    # (11,6) becomes B: message names "B" and "C"
func test_declared_link_that_is_walled_off()
func test_territory_split_in_two()
func test_two_nodes_in_one_territory()
func test_unknown_content_ids_are_reported()      # object 'old_mine' and terrain 'lava' both named
func test_guard_zone_blocks_travel_only_when_asked()
```

- [ ] Implement, verify, commit.

### Task 6: Map file

**Files:** `sim/adventure/map/adventure_map_codec.gd`, `adventure_map_file.gd`; test `tests/sim/adventure/test_adventure_map_codec.gd`.

**Produces:** `AdventureMapCodec.encode(map) -> PackedByteArray`, `decode(bytes) -> SimResult`, `content_hash(map) -> String` (SHA-256 hex of the JSON body, independent of compression); `AdventureMapFile.EXTENSION := "mwmap"`, `write(path, map) -> SimResult`, `read(path) -> SimResult`.

- [ ] **Tests**

```gdscript
func test_round_trip()                   # decode(encode(m)).to_dict() == m.to_dict()
func test_seed_round_trips_exactly()     # 9223372036854775807 and -1
func test_decode_rejects_bad_files()     # empty; "PNG"; cut in half; one flipped byte; container version 2;
                                         # body size over 4 MiB: each fails with its own message, no push_error
func test_content_hash_is_stable()       # two builds of doc_example() hash the same; moving one object changes it
func test_write_and_read_file()          # user://test_maps/x.mwmap; a missing file is an error value
```

- [ ] Implement, verify, commit.

### Task 7: Templates

**Files:** `sim/adventure/template/*.gd`, `data/adventure/templates/{border_duel,three_crowns,four_corners}.json`; test `tests/sim/adventure/test_world_template.gd`.

**Produces:**
- `WorldTemplate`: `id`, `name`, `description`, `regions: Array[RegionSpec]`, `connections: Array[ConnectionSpec]`; `player_count()`, `validate(rules) -> PackedStringArray` (the rules of Design §3).
- `RegionSpec`: `id`, `name`, `at`, `start`, `cities`, `nodes: Vector2i`, `theme`, `content`, `guard`. `ConnectionSpec`: `from`, `to` (region indices), `crossings`, `guard`.
- `WorldTemplateParser.parse(text) -> SimResult` (shape only, through `JsonReader`). `WorldTemplateLibrary.load_all(dir, rules) -> SimResult` (id → `WorldTemplate`; reads text with `FileAccess`, finds files with `ContentIndex.files(dir, ".json")`; errors prefixed with the file name), `DEFAULT_DIR`.

- [ ] **Tests:** `test_parses_the_border_duel_example`; one test per rule in Design §3 with its message, including `test_start_regions_must_match` ("start regions 'west' and 'east' differ in nodes") and `test_disconnected_graph`; `test_all_errors_are_reported_together` (3 mistakes → 3 messages); `test_library_loads_the_shipped_templates` (3 ids, player counts 2, 3, 4).
- [ ] Implement, verify, commit.

### Task 8: Layout, regions, territories

**Files:** `sim/adventure/gen/world_gen_request.gd`, `world_gen_context.gd`, `balanced_growth.gd`, `steps/world_gen_step.gd`, `layout_step.gd`, `region_step.gd`, `territory_step.gd`; test `tests/sim/adventure/gen/test_world_layout.gd`.

**Produces:**
- `WorldGenRequest`: `template`, `seed`. `WorldGenStep.run(ctx) -> void`; a step gives up with `ctx.fail(reason)` and later steps are skipped.
- `WorldGenContext`: `request`, `rules`, `random`, `size`, `region_of`, `territory_of`, `blocked`, `road`, `occupied` (`PackedByteArray` per tile), `region_plans`, `territory_plans` (region, is_city, seat, target), `links`, `terrain_ids`, `terrain`, `objects`, `guards`, `failure: String`, `noise(salt, lattice) -> PackedInt32Array`.
- `BalancedGrowth.grow(size, open: PackedByteArray, seeds: PackedInt32Array, targets: PackedInt32Array, noise: PackedInt32Array) -> PackedByteArray` (owner index, 255 = none).
- `LayoutStep.size_for(target_tiles: int, tuning) -> int`.

- [ ] **Tests**

```gdscript
func test_sizes_follow_the_template()        # targets of 3 / 7 / 9 regions with 4 nodes: 72 / 112 / 128
func test_growth_claims_all_in_proportion()  # 40x40, targets 1:1:2: every tile owned, shares within 10 %
func test_grown_areas_are_connected()        # 4-connected, 20 seeds
func test_enclosed_seed_stops_growing()      # a walled-in seed ends; the others claim the rest
func test_every_region_gets_its_territories()   # border_duel: city + rolled nodes; starts rolled the same count
func test_layout_varies_by_seed_and_repeats()   # seed 1 twice equal; seeds 1-8 give at least 3 orientations
func test_connected_regions_that_do_not_touch_fail()
```

- [ ] Implement, verify, commit.

### Task 9: Links, ridges, crossings

**Files:** `gen/crossing_stamp.gd`, `gen/steps/border_step.gd`; test `tests/sim/adventure/gen/test_world_borders.gd`.

**Produces:** `CrossingStamp.candidates(ctx, region_a, region_b) -> Array[CrossingStamp]`, `apply(ctx)`, `centre: Vector2i`, `cells: Array[Vector2i]`; `BorderStep` fills `ctx.links`, `ctx.blocked`, and clears blocked tiles from `ctx.territory_of`.

- [ ] **Tests** (hand-made 30×20 contexts, then `border_duel` seeds 1-10)

```gdscript
func test_unlinked_pairs_never_touch()             # no 8-touch between passable tiles of unlinked territories
func test_links_inside_a_region_connect_it()
func test_regions_meet_only_at_crossings()         # exactly `crossings` links per connection, 0 for other pairs
func test_guard_on_the_centre_closes_the_crossing()  # blocking its 3x3 disconnects the two sides of that link
func test_two_crossings_use_different_pairs()
func test_no_legal_stamp_fails_the_attempt()       # reason names both regions
```

- [ ] Implement, verify, commit.

### Task 10: Nodes, roads, obstacles, terrain, objects, guards

**Files:** `gen/site_finder.gd`, `gen/steps/{node,road,obstacle,terrain,object,guard}_step.gd`; tests `tests/sim/adventure/gen/test_world_land.gd`, `test_world_objects.gd`.

**Produces:** `SiteFinder.spots(ctx, territory: int, def: MapObjectDef) -> Array[Vector2i]`: anchors where the ring rule holds, row-major; used by both nodes and objects. The six steps as described in Design §4.

- [ ] **Tests** (`border_duel`, seeds 1-5 unless noted)

```gdscript
func test_each_territory_has_one_node_of_its_kind()
func test_roads_join_nodes_and_cross_every_crossing()   # all entrances connected on road tiles only
func test_walkable_tiles_hit_the_target()               # within 20 % of 220 / 330
func test_obstacles_keep_every_link_open()
func test_patches_have_exact_percentages()              # badlands: rough == 25 % of non-road open tiles, rounded down
func test_ring_rule_holds_for_every_solid_object()
func test_home_city_has_a_gold_mine_and_a_farm()
func test_start_regions_get_the_same_objects()          # equal multisets of def ids, so equal value
func test_guard_strengths()                             # crossing level 3 -> 600; gold_mine at level 1 -> 250
func test_object_guards_stay_off_the_roads()            # Chebyshev distance >= 2 to roads and node entrances
func test_guard_level_zero_places_no_guard()
```

- [ ] Implement, verify, commit.

### Task 11: Generator, checks, fairness, tool

**Files:** `gen/world_generator.gd`, `generated_world.gd`, `world_metrics.gd`, `world_measurer.gd`, `checks/{world_check,structure_check,size_check,crossing_check,content_check}.gd`; `tools/worldgen_preview.gd`; tests `tests/sim/adventure/gen/test_world_generator.gd`, `test_world_sweep.gd`.

**Produces:**
- `WorldGenerator.new(rules)`, `GENERATOR_VERSION := 1`, `generate(request) -> SimResult` (`GeneratedWorld`: `map`, `metrics`), `set_steps(steps)`, `register_check(check)`.
- `WorldCheck.problems(map, metrics, template, rules) -> PackedStringArray`. Any problem rejects the attempt. `StructureCheck` wraps `AdventureMapValidator`; the crossing check requires each crossing's guard to close it.
- `WorldMeasurer.measure(map, rules) -> WorldMetrics`: per-territory walkable tiles, per-start figures, `spreads: Dictionary[StringName, int]`, `within_tolerance`, `attempts`, `rejections: PackedStringArray`, `to_dict()`.
- Among attempts that pass the checks, the first within tolerance wins; otherwise the one with the lowest worst spread (ties: earliest attempt).
- Tool: `--template=<id> --seeds=a..b [--sweep] [--save=<file.mwmap>] [--dump=<file.json>]` prints both ASCII layers and metrics; `--sweep` prints failure rate, share within tolerance, attempts, mean and max ms, file size.

- [ ] **Tests**

```gdscript
func test_same_request_same_map()                 # content_hash equal twice; seed 2 differs
func test_extreme_seeds()                         # 0, -1, 9223372036854775807 all generate valid maps
func test_golden_hashes()                         # seed 1 per template: pinned content_hash (bump the version to change)
func test_unrealisable_template_fails_with_a_reason()   # at [5,5] / [95,95] with regions between: names both regions
func test_best_attempt_is_kept_when_none_is_fair()      # tolerances 0: a valid map, within_tolerance == false
func test_validator_accepts_every_map()                 # sweep: 3 templates x 3 seeds
func test_file_size_budget()                            # four_corners seed 1 encodes to <= 32 KB
```

- [ ] Implement, then run `--sweep --seeds=1..50` per template. **Targets:** 0 failures, ≥ 90 % within tolerance, mean ≤ 5 s at 128². If a target is missed, tune `worldgen_tuning.tres` or profile first; record the measured numbers in `strategic-map-generation.md`. Don't loosen a tolerance without telling the user.
- [ ] Verify, commit.

### Task 12: Tile view

**Files:** `client/adventure/map_overlay_view.gd`, `map_overlay.gdshader`, `map_marker_view.gd`, `map_marker_theme.gd` + `.tres`, `terrain_palette.tres`, `map_inspector.gd`; small refactors in `client/battle/`; tests `tests/client/adventure/test_map_views.gd`, `test_map_inspector.gd`.

**Refactors** (old signatures stay and delegate, so battle code is unchanged): `BoardCoords.cells_rect(size: Vector2i) -> Rect2`; `GroundView.build_image(image, apron: Color, apron_cells: int)`; `OverlaySurface.build_size(size)`; `CellPicker.pick_in(camera, screen_pos, size)`.

**Produces:**
- `MapMarkerTheme`: `styles: Array[MapMarkerStyle]` (`key` = object def id or `guard`; `shape` DISC/SQUARE/DIAMOND/HEX, `color`, `letter`, `icon: Texture2D`), `region_colors`; `style_for(key)`.
- `MapMarkerView.build(map, rules, theme)`: one `MultiMeshInstance3D` for the shapes and one for the letters (`TextMesh`) per style key, so ≤ 38 draw calls.
- `MapOverlayView.build(map, theme)`, `region_fill: float`: one quad; a per-tile RG texture (territory + 1, region + 1) from which the shader draws thin territory and thick region borders.
- `MapInspector.describe(map, rules, cell) -> PackedStringArray`.

- [ ] **Tests:** `test_theme_covers_every_object_and_the_guard`; `test_marker_counts_match_the_map`; `test_overlay_image_encodes_territory_and_region`; `test_rebuild_replaces_the_old_map`; inspector on a gold mine ("Gold mine", "500 gold per day", "Claim: 1000 gold, 20 manpower", "Guarded: strength 250"), on plain land (territory, region, terrain) and off the map (empty).
- [ ] Implement, verify, commit.

### Task 13: Global view

**Files:** `client/adventure/map_graph_model.gd`, `map_graph_view.gd`; test `tests/client/adventure/test_map_graph_model.gd`.

**Produces:**
- `MapGraphModel.from_map(map, rules) -> MapGraphModel` (pure): `nodes` (territory, position, is_city, region), `edges` (from, to, is_crossing, guard strength, via), `region_labels` (name, centroid, start slot).
- `MapGraphView.build(model, theme)`: discs for control nodes, larger discs for cities, thin lines for open links, thick lines through the corridor for crossings with the guard's strength on them, region names. One mesh per line kind; labels through `RenderOrder.world_label`.

- [ ] **Tests:** on `doc_example()`: 4 nodes, B is the only city, edges A-B, A-C, B-D, C-D and no A-D or B-C; on `crossing_example()`: the crossing edge passes through its corridor centre and carries its guard's strength; an unguarded crossing shows no number.
- [ ] Implement, verify, commit.

### Task 14: Preview scene

**Files:** `client/adventure/map_preview.tscn` + `.gd` (composition root), `map_preview_hud.gd`, `world_gen_job.gd`, `adventure_camera.tres`; `tools/map_preview_capture.gd`; modify `sandbox_hud.gd` / `battle_sandbox.gd` (a debug-marked "World map" button that changes scene); test `tests/client/adventure/test_map_preview.gd`.

**Produces:**
- `WorldGenJob` (Node): `start(generator, request) -> bool` (false while busy), `is_busy()`, signal `finished(result: SimResult)`; runs on `WorkerThreadPool`, and waits for its task in `_exit_tree`.
- HUD: template picker, seed box with − / + / random, Generate, Tiles / Global toggle, Save, saved-map picker + Open (`user://maps/<template>_<seed>.mwmap`), Back to battle, a status line (size, regions, territories, objects, spreads, file size, attempts), an info panel for the tapped tile. Opening a file runs `AdventureMapValidator` and shows its messages instead of the map if there are any.
- `MapPreview.show_map(map, metrics)`, `set_mode(TILES | GLOBAL)`. Global hides markers, raises `region_fill` and shows the graph.

- [ ] **Tests**

```gdscript
func test_generate_shows_a_map()                     # waits for `finished`; markers and overlay are built
func test_second_generate_is_ignored_while_busy()
func test_leaving_while_generating_is_safe()         # free the scene mid-job: no error, no leak
func test_toggle_switches_views_and_keeps_the_camera()
func test_tap_shows_info_but_a_drag_or_pinch_does_not()
func test_save_then_open_shows_the_same_map()        # equal content_hash
func test_opening_a_bad_file_shows_the_error()       # the current map stays on screen
func test_controls_are_touch_sized()                 # every button >= 52 px high
```

- [ ] Implement, then capture `--states=tiles,tiles_zoomed,global,info --window=1280x720` and `1560x720` for each template and look at every picture: readable borders, no label overlap at full zoom-out, controls inside the screen.
- [ ] Verify, commit.

### Task 15: Close-out

- [ ] `CLAUDE.md`: status line, an *Adventure map* architecture block (map vs state, `AdventureTravel` as the only entry rule, steps and checks, template and codec, preview), the new `data/adventure/` layout, the new tool commands, "exports must include `*.json` and `*.mwmap`".
- [ ] Docs: status of `strategic-map-generation.md` and `items-and-map-sites.md`; the measured sweep numbers.
- [ ] Full verification below, then superpowers:requesting-code-review on the branch.

---

## Verification

1. **Suite:** `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`: all pass, test count above today's, no "leaked" lines. Repeat with `-gselect` for each new test file, and boot with `--headless --verbose --quit-after 120`.
2. **Battle generator untouched:** `test_map_presets.gd` golden maps pass without edits, and `GENERATOR_VERSION` there stays 2.
3. **Sweep:** `& $g --% --headless --path godot_files -s res://tools/worldgen_preview.gd -- --template=four_corners --seeds=1..50 --sweep`, and the same for the other two templates; compare with Task 11's targets.
4. **By hand:** run the client → "World map" → generate each template → toggle Tiles / Global → tap a city, a mine and a guard → Save → Open. Edit a template with a typo and check that the message points at it.

## Execution

Recommended: **native** (superpowers:executing-plans). I implement the tasks in order in one session, and one fresh reviewer checks the whole branch at the end. The tasks build on each other's interfaces almost linearly, so separate agents would mostly re-read the same code. Say "subagent-driven" if you prefer a fresh implementer and a review per task, which is more thorough and costs more.

Natural stopping points: after Task 7 (content, map file, templates), after Task 11 (working generator with a command-line preview), after Task 15.

## Out of scope

Match state, claiming, visiting and effects at run time; turning strength into unit stacks; fog; the 3D adventure map; artifacts and faction resources; player template folder; 5-8 player templates; Android export presets.
