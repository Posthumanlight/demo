# Milestone 9: Random Combat Map Generator Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. **No commits:** the user commits manually; "commit" steps mean "leave the work in the working tree".

**Goal:** A deterministic, integer-only, sim-side generator that builds fair 1v1 (alliance vs alliance) battle maps from data presets (*open*, *chokepoints*, *flanks*). It measures and repairs every map, and a battle can start on a generated map in the sandbox with auto-deployed armies.

**Architecture:**
- `sim/mapgen/` (pure `RefCounted`, no Nodes) runs a pipeline of small **steps** over a symmetric **canvas**. Every write is applied to the cell's whole orbit under a `MapSymmetry` strategy.
  - Steps: frame, blueprint, lanes, fill, features, cleanup.
  - The canvas has two layers: cell roles and terrain roles.
- A **measurer** turns the canvas into a `MapMetrics` report. It uses the *existing* movement rules through a generalised `Pathfinder.search`, so reachability is defined once.
- **Checks** read the metrics and emit issues, each paired with a **repair** strategy. `MapGenerator` runs measure → repair rounds, then rerolls, then falls back.
- Presets, biomes and stamps are `.tres` data.
- A builder turns a `GeneratedBattleMap` plus a template scenario's armies into a `BattleScenarioDef` with deploy zones, M8 one-tile sites and auto-deployed placements. It packs units with the same `DeployPacker` the capacity check uses.

**Tech Stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1.

**Spec:** `docs/design/procedural-battle-maps.md`, updated in Task 0 with the decisions below. Also binding: `docs/design/combat-map.md` and `docs/design/objectives-and-victory.md` §3.1 (one-tile sites).

## Decisions (Q&A, 2026-12-14)
- **Presets in M9:** *open*, *chokepoints*, *flanks*. *Centre*, *king of the hill* and *river* are later work, with nothing built for them.
- **Layouts:** 1v1 only. **A slot belongs to an alliance; this is a general rule.** Each alliance gets one edge slot (W or E), and all of an alliance's sides share that slot's deploy zone. The demo's 1+2 vs 3 works as a 1v1. A separate zone per side within an alliance (1v2), 2v2, and 3 or 4 FFA come later.
- **Objective sites stay M8 one-tile sites.** The generator reserves an `objective` area around each site tile, at least `max_footprint` wide plus a ring of 1, so every unit size can reach it and stand on it. Each site is still one tile.
- **Map sizes are odd**, so the symmetry centre is a real cell:

  | Size class | Map |
  |---|---|
  | small | 17×13 |
  | medium | 21×15 |
  | large | 25×17 |

  This replaces spec §3.3's even sizes. Sides face each other across the long (x) axis.
- **Symmetry:** `POINT` (180°) is the default. `MIRROR` (across the vertical axis) is also built and can be chosen per preset. `D2`, `ROT4` and `NONE` come later.
- **Measure and repair:** the full loop.
  - Checks: connectivity per size, front width (min cut), distinct routes, choke widths, shape ratios, contact turns, objective access, deploy capacity, and a fairness guard.
  - Repairs: carve, add lane, widen, thicken, re-threshold, deepen zone.
  - Then reroll, then fallback.
- **Biomes:** *plains* only. The role → `TerrainDef` indirection is still built.
- **Feature stamps are included:** ASCII set-pieces placed with orbit writes. Three ship: `crater_ring`, `ruined_chapel`, `bunker_line`.
- **Integration:** the sandbox gets a preset and seed picker and a "Generate" button. It starts a battle on a generated map using the demo scenario's armies, commanders and objective setup, auto-deployed into the zones. A deployment step for players is later work.

### My calls (correct me if wrong)
- **Fallback map:** the preset's own *skeleton* rather than a hand-made file. It is the frame, blueprint and lanes with every other cell `open`. It is connected and symmetric by construction, and it is measured too, so `metrics.used_fallback` is set. This removes one hand-authored map per preset. It is still "a generation never fails".
- **Lane targets:** M9 builds only `OPPOSITE`. `CENTRE` and `OBJECTIVES` exist in the enum, but validation rejects them as "not supported yet".
- **Objective slot rules:** M9 builds `CENTRE` (the centre cell), `FLANK` and `PER_LANE`. `FLANK` is a symmetric pair on the centre column at ¼ and ¾ height. `PER_LANE` is each lane's midpoint, as orbit pairs. `ON_AXIS` comes later.
- **Site ids** are `A`, `B`, `C`… in row-major order of their tiles.
- **Chokepoints:** every lane gets `chokes.per_lane` barriers with a gap width drawn from `chokes.width`. When `chokes.keep_big_route` is set, the middle lane's gap is widened to at least `max_footprint`, so big units keep exactly one way through (spec §9.2: "1x1 units have three ways through, big units one").
- **Size class from armies:** the largest alliance deploy area (Σ size²) decides it: ≤ 20 small, ≤ 40 medium, otherwise large. The result is clamped to the preset's allowed classes.
- **Repairs per round:** every failing check's repair runs in the fixed order of spec §7, then the map is measured again.
  - **Contact turns** out of range and the **fairness guard** have no repair; they cause a reroll.
  - **Too many routes** (`max_routes`, used by *flanks*) is repaired by thickening at the narrowest cut of the extra route.
- **Capacity:** a zone holds its alliance when its passable cell count is at least 150 % of the alliance's `deploy_area`, and `DeployPacker` can fit one `max_footprint` square. Auto-deploy uses the same `DeployPacker`: largest stacks first, then placement order. The front columns (facing the enemy) are filled first, then row-major.
- **Property sweep:** 200 seeds per preset, as the spec says, if the whole file runs in ≤ 60 s. Otherwise 50 in the suite and 200 in `tools/mapgen_preview.gd --sweep`, with a ruling recorded.
- `GENERATOR_VERSION := 1`.
- **Asymmetry swaps** (§4.3) are not built. The default is 0 and the preset has no field for it (YAGNI).
- **Out of scope:** the *river* `bridge` terrain, and *king of the hill* raised ground.

## Global Constraints
- **Sim purity:** `sim/mapgen/` classes extend `RefCounted` or `Resource`, never `Node`. They read no `Time`, `OS`, frame delta or physics.
- **Integer-only:** noise, thresholds and metrics are ints. Fixed point uses ×1024. No `FastNoiseLite` and no floats in generation.
- **Own RNG:** `MapGenRandom` is seeded from `hash(seed, attempt)` and is separate from `state.random`. Generating a map never changes battle rolls.
- **Determinism:**
  - Iterate cells row-major, orbits by representative index, lanes by index, directions in `GridMath.DIRECTIONS` order.
  - Sort `StringName`s by `String`.
  - The same request, seed and `GENERATOR_VERSION` give the same map.
- **Movement legality is defined once.** Reachability and step costs in the generator come from `MovementRulesFactory` rules via `Pathfinder.search`, run on probe ground units of size 1..`max_footprint` on an empty board. There is no second passability or step-cost implementation. Lane carving uses its own *cost field*, which is a generation heuristic, not legality.
- **Grid conventions:** cells are `Vector2i` with origin top-left and y down. Steps cost 2 orthogonal and 3 diagonal (`GridMath`). Anchors are the top-left of the footprint.
- **Expected failures are returned values** (`SimResult`, `PackedStringArray`, `MapIssue`). `push_error` is only for programming errors.
- **Godot 4.7 leak traps (CLAUDE.md):**
  - never name a script's own `class_name` in its instance methods;
  - subclasses' static constructors use bare `new()`;
  - Node scripts use untyped `Array`s for sim objects;
  - keep the script graph acyclic. Data bases take `RefCounted` context and cast in the leaves.
  - Check single test files with `-gselect`.
- **Commands** run from the repo root with `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`:
  - `--import` after a new `class_name`;
  - the full suite: `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`. Report the count, with no "leaked" lines.
  - The `--headless --verbose --quit-after 120` boot must be clean.
- **Tests** live in `godot_files/tests/sim/mapgen/` and `tests/client/`. `tests/` and `tools/` stay out of exports.
- **Performance:** one attempt on a large (25×17) map stays ≤ 50 ms in GDScript headless, and a whole `generate` call is < 1 s.
- **No commits** (the user commits). Leave `docs/factions/` alone. Docs come first (Task 0); CLAUDE.md is updated in the last task. Use the Edit tool for GDScript; shell heredocs have dropped `\` continuations before.

## Review Focus
1. **`max_footprint` 3 on a small (17×13) map:**
   - deploy depth ≥ 3;
   - the lane brush ≥ 3;
   - in *chokepoints*, the big-route gap ≥ 3;
   - the result validates, builds a `BattleState`, and a 3×3 probe reaches every zone and site. If not, the fallback is used and is valid.

   Tested in Tasks 9 and 10.
2. **An alliance of two sides shares one slot:**
   - capacity counts the alliance's total footprint area;
   - auto-deploy places every stack of both sides in the zone, with no overlap;
   - `BattleFactory` accepts it.

   Tested in Task 11.
3. **Extreme seeds:** 0, −1, `9223372036854775807` and attempts 0..7 hash without error and deterministically. Different attempts give different maps. Tested in Task 2.
4. **Impossible preset constraints** (e.g. `min_routes 6` on small): repair rounds hit their cap, every attempt rerolls, and the fallback is returned with `metrics.used_fallback`. It never loops forever. Tested in Task 9.
5. **Generated maps work with existing rules:**
   - flyers can't end on water;
   - an M8 site on a generated map is captured by ending a move on it;
   - `LineOfSight` and the pathfinder accept the map.

   Tested in Tasks 11 and 12.

---

### Task 0: Design docs (spec first)
**Files:** `docs/design/procedural-battle-maps.md` (the user's draft, now staged), `combat-map.md`, `objectives-and-victory.md`, `README.md`.
- [ ] **Step 1: procedural-battle-maps.md.**
  - Status: Draft → "Implemented for M9: *open*, *chokepoints*, *flanks*; 1v1 between alliances; `POINT`/`MIRROR`; *plains*; full measure/repair loop; stamps. The rest is *Future*."
  - §3.1: the request has `alliances`, and `deploy_area` is per alliance.
  - §3.2: `objective_sites` are one-tile sites with a role and a reserved area.
  - §3.3: odd sizes and the size-class thresholds.
  - §4.2: **slots belong to alliances**, as a general rule; the per-side split zones are *Future*.
  - §5.2: the site tile plus its reserved `objective` area.
  - §6.6: what capacity means.
  - §7: the skeleton fallback and the repair order (including "too many routes" → thicken; contact turns and fairness → reroll).
  - §8: the preset fields that are actually built (see Task 3).
  - §9: mark 9.3–9.5 *Future*.
  - §13: settle the questions answered here.
- [ ] **Step 2: Other docs.**
  - combat-map.md §13: scenarios may carry deploy zones, one per alliance slot.
  - objectives-and-victory.md §3.1: sites on generated maps are placed by the generator's slot rules.
  - README: add a row for procedural-battle-maps.md.

### Task 1: Pathfinder: multi-source search without a budget
**Files:**
- Modify: `sim/movement/pathfinder.gd`.
- Test: `tests/sim/movement/test_pathfinder.gd`.

**Interfaces:**
- Produces:
  - `Pathfinder.search(state: BattleState, unit: BattleUnit, sources: Array[Vector2i], budget: int = UNLIMITED) -> Reachability`, with `const UNLIMITED := -1`. It is a multi-source Dijkstra with cost 0 at each source. `ends_movement` is honoured only for non-source anchors.
  - `reachable(state, unit)` becomes `search(state, unit, [unit.anchor], unit.move_budget())`, with no behaviour change.
  - `Reachability` gains `sources` support: `origin` is the first source; `path_to` stops at any source.

- [ ] **Step 1:** Failing tests:
  - `test_search_from_two_sources_takes_the_nearer` (open 7×1 strip, sources (0,0) and (6,0): `cost_to((2,0)) == 4`, `cost_to((5,0)) == 2`);
  - `test_unlimited_budget_reaches_the_far_end` (30×1 strip, `cost_to((29,0)) == 58`);
  - all existing pathfinder and move-order tests unchanged and green.
- [ ] **Step 2:** Run; expect FAIL. **Step 3:** Implement. **Step 4:** Full suite green.

### Task 2: Generation primitives: RNG, noise, symmetry, canvas, biome
**Files:**
- Create in `sim/mapgen/`:
  - `map_gen_random.gd` (`MapGenRandom`);
  - `int_noise.gd` (`IntNoise`);
  - `map_symmetry.gd` (abstract `MapSymmetry`), `point_symmetry.gd`, `mirror_symmetry.gd`;
  - `map_canvas.gd` (`MapCanvas`);
  - `cell_role.gd` / `terrain_role.gd` (enums holders `CellRole`, `TerrainRole`);
  - `map_gen_biome.gd` (`MapGenBiome`).
- Test: `tests/sim/mapgen/test_map_primitives.gd`.

**Interfaces (Produces):**
- `MapGenRandom`:
  - `static seed_for(seed: int, attempt: int) -> int` (SplitMix64 over int64 with wrapping arithmetic);
  - `_init(seed, attempt)`;
  - `roll(min, max) -> int` (inclusive) and `chance(percent) -> bool`, over a `RandomNumberGenerator` seeded with `seed_for`;
  - `draws: int`.
- `IntNoise`:
  - `static hash3(seed: int, x: int, y: int, salt: int) -> int` (non-negative 30-bit);
  - `static value(seed, cell: Vector2i, lattice: int, octave: int) -> int`: 0..1023, bilinear in ×1024 fixed point;
  - `static field(seed, size: Vector2i, lattice: int, octaves: int) -> PackedInt32Array`: row-major, octave weights 2:1.
- `MapSymmetry`:
  - `images(cell, size: Vector2i) -> Array[Vector2i]` (the orbit including the cell, deduplicated, ascending row-major);
  - `representative(cell, size) -> Vector2i`;
  - `slot_image(slot: int) -> int`.
  - `PointSymmetry`: `(W−1−x, H−1−y)`.
  - `MirrorSymmetry`: `(W−1−x, y)`.
- `CellRole`: `FREE, DEPLOY, OBJECTIVE, LANE, KEEP_OPEN, BARRIER`.
- `TerrainRole`: `OPEN, ROUGH, LOW_OBSTACLE, HIGH_OBSTACLE, WATER`.
- `MapCanvas`:
  - `_init(size: Vector2i, symmetry: MapSymmetry)`;
  - `role_at(cell)` / `terrain_at(cell)`;
  - `write_role(cell, role)` / `write_terrain(cell, terrain_role)`, always orbit writes;
  - `is_protected(cell)` (DEPLOY, OBJECTIVE, LANE and KEEP_OPEN cells never take blocking terrain from fill);
  - `cells() -> Array[Vector2i]` (row-major);
  - `representatives() -> Array[Vector2i]`;
  - `to_ascii() -> PackedStringArray` (legend `.`, `,`, `w`, `W`, `~`);
  - `to_map_def(biome) -> BattleMapDef`.
- `MapGenBiome` (Resource): `id`, plus `open`, `rough`, `low_obstacle`, `high_obstacle`, `water: TerrainDef`. When `water` is null it falls back to `high_obstacle`. It has `terrain_for(role) -> TerrainDef` and `validate()`.

- [ ] **Step 1:** Failing tests:
  - `seed_for` is deterministic for seeds 0, −1 and `9223372036854775807` and attempts 0..7, and attempts differ (Review Focus 3);
  - `IntNoise.value` stays in 0..1023, and pinned golden values for (seed 1, cells (0,0), (5,3)) are observed once and pinned;
  - **symmetry property:** for both groups on 17×13, every cell's `images` contains the cell; the orbit is closed (the images of an image are the same set); `representative` is the minimum; the centre (8,6) is its own image under POINT, and column 8 is fixed under MIRROR;
  - every canvas write leaves `terrain_at(c) == terrain_at(image)` for all cells;
  - `to_map_def` validates and round-trips through `to_ascii`.
- [ ] **Steps 2–4:** FAIL, then implement, `--import`, full suite green.

### Task 3: Data model: preset, request, result, stamps
**Files:**
- Create in `sim/mapgen/`:
  - `map_gen_preset.gd`, `map_gen_lanes.gd`, `map_gen_chokes.gd`, `map_gen_area_rule.gd`, `map_gen_objective_slot.gd`, `map_gen_constraints.gd`, `map_gen_feature.gd`, `map_gen_stamp.gd` (all Resources);
  - `map_gen_request.gd`, `generated_battle_map.gd`, `generated_site.gd`, `map_size_class.gd` (RefCounted).
- Test: `tests/sim/mapgen/test_map_gen_data.gd`.

**Interfaces (Produces; Resources list only the fields M9 builds):**
- `MapGenPreset`:
  - `id`, `display_name`, `description`;
  - `size_classes: Array[int]` (`MapSizeClass.SMALL / MEDIUM / LARGE`);
  - `symmetry: Symmetry {POINT, MIRROR}`;
  - `deploy_depth: int = 2` (raised to at least `max_footprint`);
  - `lanes: MapGenLanes`, `chokes: MapGenChokes`;
  - `keep_open: Array[MapGenAreaRule]`, `barriers: Array[MapGenAreaRule]`;
  - `objectives: Array[MapGenObjectiveSlot]`;
  - `fill_weights: Dictionary[int, int]` (TerrainRole → percent of free cells; the rest is OPEN);
  - `noise_lattice: int = 4`, `smoothing_rounds: int = 1`;
  - `features: Array[MapGenFeature]`;
  - `constraints: MapGenConstraints`;
  - `max_repair_rounds := 4`, `max_attempts := 8`;
  - `validate() -> PackedStringArray`: ranges ordered, percents sum ≤ 100, `lanes.target == OPPOSITE` only ("lane target %s is not supported yet").
- `MapGenLanes`: `count: Vector2i`, `width_extra`, `wiggle`, `target {OPPOSITE, CENTRE, OBJECTIVES}`, `rough_allowed`, `narrow_lanes_ok`.
- `MapGenChokes`: `per_lane`, `width: Vector2i`, `keep_big_route: bool`.
- `MapGenAreaRule`: `rect_permille: Rect2i` (x, y, w, h in ‰ of W and H, snapped to cells, orbit-written).
- `MapGenObjectiveSlot`: `rule {CENTRE, FLANK, PER_LANE}`, `role: StringName`.
- `MapGenFeature`: `stamp: MapGenStamp`, `count: Vector2i`.
- `MapGenStamp`: `id`, `rows: PackedStringArray` (legend `.`=OPEN, `,`=ROUGH, `w`=LOW, `W`=HIGH, `~`=WATER, ` ` = leave as is); `validate()`.
- `MapGenConstraints`:
  - `min_routes`, `min_routes_large`, `max_routes` (0 = no cap);
  - `choke_width: Vector2i` ((0,0) = no check);
  - `min_front_width`;
  - `open_pct`, `rough_pct`, `blocking_pct: Vector2i` (percent ranges of all cells; (0,100) default);
  - `contact_turns: Vector2i`, `max_sightline` (0 = none);
  - `fairness_tolerance := 2`, `route_separation := 3`, `route_slack_pct := 50`.
- `MapSizeClass`: `const SMALL := 0, MEDIUM := 1, LARGE := 2`; `static size_of(cls) -> Vector2i` (17×13 / 21×15 / 25×17); `static for_area(max_alliance_area) -> int` (≤ 20 / ≤ 40 / else).
- `MapGenRequest`:
  - `preset`, `biome`;
  - `alliances: Array[PackedInt32Array]` (exactly 2 in M9, each sorted);
  - `max_footprint: int` (1..3);
  - `deploy_area: Array[int]` (per alliance, same order);
  - `size_class: int`, `seed: int`;
  - `validate() -> PackedStringArray`;
  - `static for_armies(preset, biome, alliances, footprints_by_side: Dictionary[int, PackedInt32Array], seed) -> MapGenRequest`, which computes `max_footprint`, `deploy_area` and `size_class` (clamped to the preset).
- `GeneratedSite`: `cell`, `role`, `reserved: Array[Vector2i]`.
- `GeneratedBattleMap`:
  - `map: BattleMapDef`;
  - `deploy_zones: Array` (per alliance slot: `{"sides": PackedInt32Array, "cells": Array[Vector2i]}`, slot 0 = W);
  - `sites: Array[GeneratedSite]` (row-major);
  - `metrics: MapMetrics`;
  - `seed`, `attempt`, `generator_version`, `preset_id`, `used_fallback`.

- [ ] **Step 1:** Failing tests:
  - validation errors, each with its specific message: a percent sum above 100, an inverted range, an unsupported lane target, a stamp with an unknown character, a request with 3 alliances or `max_footprint` 4;
  - `for_armies` on the demo armies (1+2 vs 3) gives `max_footprint 3` (the titan) and the right per-alliance areas;
  - the `for_area` thresholds.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 4: Analysis primitives: anchor graph, min cut, routes, packing
**Files:**
- Create in `sim/mapgen/analysis/`:
  - `probe_board.gd` (`ProbeBoard`: builds a `BattleState` with no units from a `BattleMapDef`, and probe `BattleUnit`s of size *s*, ground mode, using an inline `UnitDef`);
  - `anchor_graph.gd` (`AnchorGraph`);
  - `min_cut.gd` (`MinCut`);
  - `route_finder.gd` (`RouteFinder`);
  - `deploy_packer.gd` (`DeployPacker`).
- Test: `tests/sim/mapgen/test_map_analysis.gd`, with hand-made ASCII fixtures built through `AsciiMapParser`.

**Interfaces (Produces):**
- `ProbeBoard`: `_init(map: BattleMapDef, rules: RulesData)`, `state: BattleState`, `probe(size: int) -> BattleUnit` (cached per size).
- `AnchorGraph`:
  - `_init(board: ProbeBoard, size: int, pathfinder: Pathfinder)`;
  - `costs_from(cells: Array[Vector2i]) -> Dictionary[Vector2i, int]`. Sources are every anchor whose footprint lies inside `cells`; the search is `Pathfinder.search` with `UNLIMITED`.
  - `anchors() -> Array[Vector2i]`;
  - `neighbours(anchor) -> Array` of `[Vector2i, cost]`, using the same `MovementRuleSet.cost_of_step`.
- `MinCut.vertex_cut(graph: AnchorGraph, sources: Array[Vector2i], sinks: Array[Vector2i]) -> Array[Vector2i]`: unit vertex capacities, by splitting nodes and running Edmonds–Karp. It returns the cut cells in row-major order; the width is `size()`.
- `RouteFinder.routes(graph, from_cells, to_cells, separation: int, slack_pct: int, max_routes: int) -> Array` of paths (each an `Array[Vector2i]`). It uses iterative penalised shortest paths (penalty `+20` per anchor within `separation`). It counts the paths within `slack_pct` of the first path's unpenalised cost and stops at `max_routes + 1`.
- `DeployPacker`:
  - `static pack(zone: Array[Vector2i], passable: Callable, sizes: Array[int], front_x_desc: bool) -> Array[Vector2i]`: anchors in the input order, or `[]` if it doesn't fit. Largest first, then input index; front columns first, then row-major. Footprints must lie inside the zone and on passable cells, without overlap.
  - `static fits(zone, passable, size) -> bool`.

- [ ] **Step 1:** Failing tests with exact values:
  - **wall with two 1-wide gaps** (11×7 fixture): `vertex_cut` width 2 for size 1. For size 2 the zones are disconnected (`costs_from` lacks the far zone).
  - **open 11×7:** cut width 7; `RouteFinder` counts 1 route.
  - **two lanes separated by a 3-wide wall block:** 2 routes, `separation 3`.
  - `costs_from` on an open strip equals 2 per orthogonal step, and rough doubles it (it really uses `TerrainCostRule`).
  - **DeployPacker** packs `[3, 1, 1, 2]` into a 3×13 zone, deterministic anchors pinned; returns `[]` when it can't fit.
- [ ] **Steps 2–4:** FAIL, implement, green. Keep the max-flow on ≤ 425 nodes under a few ms.

### Task 5: Metrics, measurer and checks
**Files:**
- Create in `sim/mapgen/`:
  - `map_metrics.gd` (`MapMetrics`), `map_measurer.gd` (`MapMeasurer`);
  - `checks/map_check.gd` (abstract `MapCheck`), `checks/map_issue.gd` (`MapIssue`);
  - checks: `connectivity_check.gd`, `capacity_check.gd`, `route_check.gd`, `choke_width_check.gd`, `front_width_check.gd`, `shape_check.gd`, `contact_turns_check.gd`, `objective_access_check.gd`, `fairness_check.gd`;
  - `checks/map_checks.gd` (`MapChecks`: the default ordered list).
- Test: `tests/sim/mapgen/test_map_checks.gd`.

**Interfaces (Produces):**
- `MapMetrics` (plain data, `to_dict()`):
  - `connected: Dictionary[int, bool]` (by size);
  - `front_width`, `min_cut_cells`;
  - `routes_small`, `routes_large`, `route_choke_widths: Array[int]`;
  - `route_paths` (for repairs);
  - `open_pct`, `rough_pct`, `blocking_pct`;
  - `max_sightline`;
  - `contact_cost: Dictionary[int, Array]` (per size: cost from slot 0 and from slot 1);
  - `contact_turns`;
  - `objective_costs` (per size, per site, per slot);
  - `site_reachable`;
  - `exposure: Array[int]` (per slot, percent);
  - `zone_capacity_ok: Array[bool]`;
  - `repairs: Array[String]`, `attempts`, `used_fallback`.
- `MapMeasurer.measure(ctx: MapGenContext) -> MapMetrics`. It builds a `ProbeBoard` once, and an `AnchorGraph` per size 1..`max_footprint`.
  - Contact turns = `ceil(contact_cost(size 1) / 10)`.
  - The sightline is the longest run of cells with no height ≥ 1 terrain along any row, through the centre column.
  - Exposure uses `LineOfSight.terrain_blocks` / `height_blocks` at threshold 1 between zone cells.
- `MapCheck.evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]`. A `MapIssue` has `check: StringName`, `repair: StringName` (`&"carve"`, `&"add_lane"`, `&"widen"`, `&"thicken"`, `&"rethreshold"`, `&"deepen_zone"`, `&"reroll"`), `size: int`, `cells: Array[Vector2i]` and `message: String`.
- `MapChecks.default() -> Array[MapCheck]` in spec §7 order: connectivity, capacity, routes, choke width, front width, shape, objective access, contact turns, fairness. Each check reads only `MapMetrics` and the preset's constraints (SRP; no measuring inside checks).

- [ ] **Step 1:** Failing tests: one fixture map per check that fails exactly that check with the expected `repair` id, plus a fixture that passes every check. Fairness gets a deliberately asymmetric fixture with spread > 2 → `reroll`.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 6: Pipeline: context, frame and blueprint steps
**Files:**
- Create in `sim/mapgen/`:
  - `map_gen_context.gd` (`MapGenContext`);
  - `steps/map_gen_step.gd` (abstract `MapGenStep`), `steps/frame_step.gd`, `steps/blueprint_step.gd`.
- Test: `tests/sim/mapgen/test_frame_blueprint.gd`.

**Interfaces (Produces):**
- `MapGenContext`:
  - `request`, `preset`, `random: MapGenRandom`, `canvas: MapCanvas`, `symmetry: MapSymmetry`;
  - `zones: Array` (per slot: `Array[Vector2i]`);
  - `exits: Array` (per slot: `Array[Vector2i]`, one per planned lane);
  - `lane_count: int`, `lanes: Array` (per lane: `Array[Vector2i]`, the representative path);
  - `sites: Array[GeneratedSite]`, `fill_values: PackedInt32Array`.
- `MapGenStep.run(ctx: MapGenContext) -> void`.
- `FrameStep`:
  - the size from the class;
  - the symmetry from the preset;
  - the slot 0 zone is a W-edge band `depth = max(deploy_depth, max_footprint)` columns deep, full height (CellRole.DEPLOY, via orbit writes, which also makes slot 1 the E edge);
  - `lane_count = random.roll(lanes.count.x, lanes.count.y)`;
  - exits on the zone's inner column at rows `(i * 2 + 1) * H / (2 * lane_count)`.
- `BlueprintStep`:
  - writes `keep_open` and `barriers` rects;
  - places `CENTRE` and `FLANK` sites. `PER_LANE` sites are placed by `LaneStep`.
  - Each site tile gets a reserved square `max_footprint + 2` wide, centred, clipped to bounds, as CellRole.OBJECTIVE. It records a `GeneratedSite`.

- [ ] **Step 1:** Failing tests:
  - for small/medium/large and both symmetries, the zones are images of each other, depth ≥ `max_footprint` (3 → 3 columns), and the exits are on the inner column;
  - a `CENTRE` site on 17×13 is at (8,6) and is its own image;
  - the `FLANK` pair is at (8,3)/(8,9) on 17×13 and they are images;
  - the reserved area contains a full `max_footprint` square around the tile;
  - barrier rects are orbit-symmetric.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 7: Lanes and chokes
**Files:**
- Create: `steps/lane_step.gd` (`LaneStep`).
- Test: `tests/sim/mapgen/test_lanes.gd`.

**Interfaces:**
- Consumes: the `MapGenContext` exits and canvas, and `IntNoise`.
- Produces: `LaneStep`.
  - For each lane *i*: 1–3 waypoints in the representative half, aimed at height `(2i+1)·H / (2·lane_count)` and jittered by `wiggle`.
  - A* on the cell grid with cost `10 + noise·wiggle/1024 + spread_penalty`, where `spread_penalty = 30 / (1 + distance to already-carved lane cells)` and is 0 beyond 3.
  - Carve with a square brush `max_footprint + width_extra` wide (CellRole.LANE).
  - Chokes: `per_lane` perpendicular barrier lines across the lane's middle third (CellRole.BARRIER), with a gap of `random.roll(width.x, width.y)` cells.
  - When `keep_big_route` is set, the middle lane's gap is `max(gap, max_footprint)`.
  - Lanes and chokes are all orbit writes.
  - `PER_LANE` sites go at each lane's path midpoint.
  - `lane_count == 0` (*open*) carves nothing.

- [ ] **Step 1:** Failing tests:
  - lanes connect the exits (a 1×1 BFS over non-BARRIER cells);
  - the lane cells are symmetric;
  - the brush width ≥ `max_footprint`;
  - the choke gap widths are exactly the rolled widths (measured across the barrier line), and the big-route gap ≥ `max_footprint`;
  - two lanes are ≥ 2 cells apart at their midpoints (spread penalty);
  - the same seed gives the same lanes.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 8: Fill, smoothing, features, cleanup
**Files:**
- Create: `steps/fill_step.gd`, `steps/feature_step.gd`, `steps/cleanup_step.gd`.
- Test: `tests/sim/mapgen/test_fill_features_cleanup.gd`.

**Interfaces (Produces):**
- `FillStep`:
  - takes `IntNoise.field` over the representatives of FREE cells;
  - sorts the (value, index) pairs and assigns terrain roles by `fill_weights` so the percentages are exact over representatives;
  - runs `smoothing_rounds` of the 5-of-8 cellular automaton (only on FREE cells; out-of-bounds counts as blocking);
  - LANE cells get ROUGH only if `rough_allowed` and the noise is in the top `fill_weights[ROUGH]` %;
  - KEEP_OPEN, OBJECTIVE and DEPLOY stay OPEN, or ROUGH where the spec allows (OBJECTIVE / KEEP_OPEN).
  - It stores `ctx.fill_values` for `rethreshold`.
- `FeatureStep`: for each feature, `random.roll(count)` placements at random FREE representatives where the whole stamp fits on FREE cells. It writes non-space stamp cells as orbit writes and skips a placement after 20 failed tries.
- `CleanupStep`:
  - **pockets:** passable cells unreachable by 1×1 (flood fill from the zones over passable terrain) → HIGH_OBSTACLE;
  - **slivers:** single passable cells that no 1×1 footprint path uses (dead-end cells enclosed on ≥ 7 sides) → HIGH_OBSTACLE;
  - 1-cell obstacles inside LANE → OPEN.

- [ ] **Step 1:** Failing tests:
  - with `fill_weights {HIGH: 10}` the HIGH share of FREE representatives is exactly 10 % (rounded down);
  - protected roles never get blocking terrain;
  - smoothing removes an isolated single obstacle in a FREE field;
  - a stamp lands whole and symmetric;
  - a sealed pocket becomes HIGH_OBSTACLE;
  - the canvas stays symmetric after every step.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 9: Repairs and the generator
**Files:**
- Create:
  - `repairs/map_repair.gd` (abstract `MapRepair`), `repairs/carve_repair.gd`, `add_lane_repair.gd`, `widen_repair.gd`, `thicken_repair.gd`, `rethreshold_repair.gd`, `deepen_zone_repair.gd`;
  - `map_generator.gd` (`MapGenerator`).
- Modify: `battle_services.gd` (`mapgen: MapGenerator`).
- Test: `tests/sim/mapgen/test_map_generator.gd`.

**Interfaces (Produces):**
- `MapRepair.apply(ctx: MapGenContext, issue: MapIssue) -> bool`: true if it changed the canvas; all writes are orbit writes.
  - **Carve:** cheapest path between the issue's endpoints in a carve graph where blocking cells cost 50; turn them OPEN with a `size`-wide brush.
  - **AddLane:** reuse `LaneStep`'s lane routine through the region farthest from the existing route paths.
  - **Widen:** open the issue cells plus neighbours up to the needed width.
  - **Thicken:** turn FREE neighbours of the issue cells into HIGH_OBSTACLE.
  - **Rethreshold:** reassign FREE terrain from `ctx.fill_values` with weights nudged toward the violated range by its gap.
  - **DeepenZone:** add one column to both zones.
- `MapGenerator`:
  - `const GENERATOR_VERSION := 1`;
  - `_init(rules: RulesData, pathfinder: Pathfinder)`;
  - `generate(request: MapGenRequest) -> GeneratedBattleMap`.
  - For each attempt in `0..max_attempts-1`: run the steps [Frame, Blueprint, Lane, Fill, Feature, Cleanup]. Then up to `max_repair_rounds` times: measure, collect issues from `MapChecks.default()` in order, stop if there are none, stop this attempt if any issue is `reroll`, else apply each issue's repair in order and record `"<check>→<repair>"` in metrics.
  - After the attempts: the skeleton fallback (Frame + Blueprint + Lane, with everything else OPEN), measured, `used_fallback = true`.
  - The result's `map` comes from `to_map_def(biome)`; zones and sites come from the context; provenance is filled in.
  - The steps, checks and repairs are injected lists, so new ones are added by registration (OCP), like `BattleServices` wiring.
- Wire it as `BattleServices.mapgen`.

- [ ] **Step 1:** Failing tests:
  - a hand-made blueprint sealed by a wall is repaired by carving, not rerolled (`metrics.attempts == 1`, `repairs` has `"connectivity→carve"`);
  - a 1-wide gap with `max_footprint 3` is widened;
  - Review Focus 4 (`min_routes 6` on small): returns the fallback with `used_fallback`, and the fallback passes connectivity;
  - the same request twice gives an identical `to_ascii`, zones, sites and metrics dict;
  - attempt 0 and attempt 1 differ;
  - the result builds a `BattleState` with `BattleFactory`.
- [ ] **Steps 2–4:** FAIL, implement, green. Time one large generation (Global Constraints: ≤ 50 ms per attempt). Report it.

### Task 10: Shipped presets, biome, stamps; golden and sweep tests; preview tool
**Files:**
- Create:
  - `data/mapgen/presets/{open,chokepoints,flanks}.tres`;
  - `data/mapgen/biomes/plains.tres`;
  - `data/mapgen/stamps/{crater_ring,ruined_chapel,bunker_line}.tres`;
  - `tools/mapgen_preview.gd` (`extends SceneTree`; args `--preset=<id> --seeds=a..b [--size=small] [--footprint=3] [--sweep]`; prints ASCII with `1`/`2` zones and `A`… sites, then the metrics dict).
- Tests: `tests/sim/mapgen/test_map_presets.gd` (golden), `tests/sim/mapgen/test_map_sweep.gd` (property sweep); `tests/sim/data/test_data_integrity.gd` (every preset, biome and stamp validates).
- **Preset values** (from spec §9; percents are of FREE cells for `fill_weights` and of all cells for constraints):

  | Preset | Lanes | Chokes | Areas | Objectives | Fill weights | Key constraints | Features |
  |---|---|---|---|---|---|---|---|
  | `open` | count (0,0) | — | — | CENTRE, FLANK | ROUGH 8, LOW 4, HIGH 2 | front width ≥ 8; blocking ≤ 8 %; open ≥ 80 %; contact turns 2–4 | crater_ring 0–1 |
  | `chokepoints` | count (3,3), width_extra 0, wiggle 1, narrow_lanes_ok | per_lane 1, width (1,2), keep_big_route | barriers: two full-height bands at x 30–40 ‰ and 60–70 ‰ (the lanes cut the gaps) | CENTRE, FLANK | ROUGH 6, HIGH 4 | routes ≥ 3 (1x1), ≥ 1 (max); choke width 1–2 for 1x1 routes; blocking ≥ 12 % | bunker_line 0–1 |
  | `flanks` | count (2,2), width_extra 1, wiggle 1 | — | barrier: centre block x 250–750 ‰, y 250–750 ‰ | PER_LANE | ROUGH 6, LOW 3 | routes min 2 / max 2; min_routes_large 2; contact turns 2–5 | ruined_chapel 0–1 |

  All three use POINT symmetry, every size class, `deploy_depth 2`, `smoothing 1`. The biome maps roles to `data/terrain/{open,rough,low_wall,high_wall,water}.tres`.
- [ ] **Step 1: Failing tests:**
  - **golden:** 3 seeds (1, 2, 3) per preset at small size and footprint 2 give pinned ASCII and zones/sites. Observe them once and pin them; note this in the test and the report.
  - **sweep (Review Focus 1):** for every preset × seeds × `max_footprint` {1, 2, 3} × size {small, large}, the result validates, `BattleFactory` builds a state from a minimal two-alliance scenario on it, and every hard constraint in `metrics` holds or `used_fallback` is set. Report the fallback rate per preset; it should be < 5 %, and if not, tune the preset values and record the change.
  - **data integrity:** every preset, biome and stamp validates.
- [ ] **Step 2:** Create the data, `--import`, tune until green. Run the preview tool for each preset and paste one map per preset into the report.
- [ ] **Step 3:** Full suite green. Record the sweep file's runtime (the 60 s rule in My calls).

### Task 11: Deploy zones in scenarios, builder from a generated map, auto-deploy
**Files:**
- Create: `sim/data/deploy_zone.gd` (`DeployZone` Resource: `sides: PackedInt32Array`, `cells: Array[Vector2i]`), `sim/mapgen/generated_scenario_builder.gd` (`GeneratedScenarioBuilder`).
- Modify: `sim/data/battle_scenario_def.gd` (`@export var deploy_zones: Array[DeployZone]`), `sim/battle/battle_factory.gd` (validation), `tests/helpers/battle_builder.gd` (`.deploy_zone(sides, cells)`).
- Test: `tests/sim/mapgen/test_generated_scenario.gd`, `tests/sim/battle/test_battle_factory.gd`.

**Interfaces (Produces):**
- `BattleFactory`, when `deploy_zones` is non-empty, also checks:
  - each zone's cells are in bounds and passable;
  - a side is in at most one zone;
  - every placement's footprint lies inside the zone that lists its side.

  Errors are returned, e.g. `"placement %d is outside side %d's deploy zone"`.
- `GeneratedScenarioBuilder`:
  - `static request_for(template: BattleScenarioDef, preset, biome, seed) -> MapGenRequest`: armies, alliances and footprints from the template;
  - `static build(template: BattleScenarioDef, generated: GeneratedBattleMap) -> SimResult` (`BattleScenarioDef`):
    - the map and zones come from `generated`;
    - placements are the template's (unit, side, count), re-anchored by `DeployPacker` per alliance zone. Facing is the zone's slot (W zone faces east). Order: the alliance's sides ascending, then placement order.
    - Commanders and alliances are copied.
    - `objectives` is a copy of the template's `ObjectiveSetup`, with `sites` replaced by the generated tiles as `ObjectiveSite` ids `A`, `B`… (display "Site A"…).
    - Fails with an error if packing fails.

- [ ] **Step 1:** Failing tests:
  - **Review Focus 2:** the demo template (1+2 vs 3, with a titan) on *open* small: every placement is inside its alliance zone with no overlap; `BattleFactory` accepts it; the sites are `A`/`B`/`C`.
  - a placement outside its zone is rejected by the factory;
  - building twice gives identical placements;
  - **Review Focus 5:**
    - a unit moving onto generated site `A` captures it (M8);
    - a flyer can't end on a water cell of a generated map (use a fixture biome with water weight);
    - `LineOfSight.has_line` runs on the generated state.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 12: Sandbox: generate a battle
**Files:**
- Modify:
  - `client/battle/battle_sandbox.gd` (a composition-root method `start_battle(scenario: BattleScenarioDef, seed: int)` used both for the demo and for generated maps, tearing down and rebuilding the views and controller);
  - `client/battle/sandbox_hud.gd` (a map panel: preset cycle button, seed − / + buttons, a "Generate" button, all ≥ 52 px; a "Zones" toggle; the map provenance line "open · seed 7 · v1 (fallback)");
  - `client/battle/highlight_view.gd` (`LAYER_DEPLOY`).
- Test: `tests/client/test_sandbox_mapgen.gd`.

**Interfaces:**
- Consumes: `GeneratedScenarioBuilder.request_for` and `build`, `BattleServices.mapgen.generate`, and the presets in `data/mapgen/presets/` (listed via `DirAccess` and sorted by file name).
- Produces: the HUD signal `generate_requested(preset_id: StringName, seed: int)`. Pressing "Generate" builds a scenario from the demo template plus the generated map and restarts the battle through `start_battle`. "Zones" shows both alliance zones on `LAYER_DEPLOY`. The default start is still the hand-made demo scenario. No `.tscn` edits.

- [ ] **Step 1:** Failing tests:
  - pressing Generate with `chokepoints` and seed 5 restarts with a 17×13 or larger board;
  - the board view tile count matches the map;
  - the units views exist for every placement;
  - the HUD provenance line names the preset and seed;
  - the Zones toggle shows the deploy layer;
  - generating twice with the same preset and seed gives the same board.
- [ ] **Steps 2–4:** FAIL, implement, green; the boot is clean.

### Task 13: CLAUDE.md and final verification
- [ ] **Step 1: CLAUDE.md.** Add a **Map generation** bullet:
  - `sim/mapgen/` pipeline: `MapGenStep`s over a `MapCanvas` with orbit writes (`MapSymmetry`); `MapGenRandom` is separate from `state.random`; integer `IntNoise`;
  - `MapMeasurer` → `MapMetrics` → `MapCheck`s → `MapIssue`s → `MapRepair`s; reroll; skeleton fallback;
  - reachability only through `Pathfinder.search` with probe units (`ProbeBoard`, `AnchorGraph`);
  - presets, biomes and stamps in `data/mapgen/`; "new presets are data; a new step, check or repair is one class registered on `MapGenerator`";
  - `GENERATOR_VERSION` is bumped when the golden tests change;
  - `DeployZone` belongs to an alliance slot; `GeneratedScenarioBuilder` + `DeployPacker` (shared with the capacity check);
  - `tools/mapgen_preview.gd` in Commands.
- [ ] **Step 2: Final verification:**
  - `--import`, then the full suite green with the count, no leaks;
  - every new test file clean alone;
  - the verbose boot is clean;
  - the preview tool prints a map for each preset;
  - **manual:** in the sandbox, Generate each preset at a few seeds; check the map looks like its §9 sketch, the zones toggle works, and a battle plays.

## Raised issues (not in M9)
- *Centre*, *king of the hill* and *river* (with `bridge` terrain); lane targets `CENTRE` and `OBJECTIVES`; `ON_AXIS` sites.
- 1v2 split zones, 2v2 (`D2`), 4 FFA (`ROT4`), 3 FFA (measured fairness and slot repair); asymmetry swaps.
- Biomes *ruined city* and *marsh*; per-tile preset weights from the adventure map; a player deployment step.
- Multi-tile objective sites (spec §3.2 areas) if the M8 one-tile rule is revisited.
- A 3D debug overlay of lanes and min-cut cells (only the preview tool's metrics in M9).

## Execution: subagents or native

**Recommendation: subagent-driven, with the docs (Task 0) and the CLAUDE.md/verification task (Task 13) done natively,** as in M8.
- **Why:**
  - It's 14 tasks. Most are algorithmic: max-flow, penalised routes, A* lanes, cellular automaton, repairs. Each carries a heavy TDD cycle and leak checks, which would overflow one context several times.
  - The tasks hand off through explicit interfaces (the canvas, the context, metrics → checks → repairs), which suits fresh implementers.
  - Independent reviews matter here: a subtle symmetry or determinism slip in one step silently breaks fairness for every later map, and the golden tests would then pin the wrong output.
- **Native costs less**, but this conversation is already long, and it would compact mid-milestone and lose the rulings.
- **Model mix:**
  - opus for Tasks 4 (min cut, routes), 7 (lanes), 9 (repairs and generator) and 10 (tuning presets against the sweep);
  - sonnet for 1, 2, 3, 5, 6, 8, 11 and 12.
- **Process:** one combined spec+quality review per task; the M8 tree-snapshot helpers; the "no commits" rule; one final whole-milestone review on opus.
