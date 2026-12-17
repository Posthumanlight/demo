# M10: Line of sight (binary, tag-driven) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (recommended, see the last section) or superpowers:subagent-driven-development. Steps use checkboxes. **No commits:** the user commits; "commit" means leave the work in the working tree. At execution start, copy this plan to `docs/superpowers/plans/2026-12-17-m10-line-of-sight.md`.

**Goal:** Replace the height-based line of sight with one shared, binary system: a cell either applies line of sight or not, hostile units block, forest hides units fully inside it, and tags ([Towering], [Artillery], blocking overrides) change who needs or blocks a line.

**Architecture:** A new `sim/sight/` package is the only home of line-of-sight rules. Geometry (`SightLine`, the supercover trace + corner rule) is separated from *what blocks* (`SightBlockers` strategies: terrain-only, or terrain + units for one viewer), *who is hidden* (`Concealment`), *who is exempt* (tags, `SightTags`) and the facade `LineOfSight.can_see`. Every caller (attacks, unit-targeted abilities, the line ability shape, the map generator's metrics) goes through these pieces; nothing re-implements the trace or the per-cell rule.

**Tech stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `docs/design/attacks-and-damage.md` §3 (rewritten in Task 0), `combat-map.md` §3/§9/§14, `tags.md`.

## Context

Line of sight exists today (`sim/combat/line_of_sight.gd`) but compares heights: terrain `height` (low wall 1, high wall 2) and a unit `height` stat (= size), so a 2x2 shooter fires over low walls and every unit, friend or foe, blocks. The user wants a simpler, binary model and new terrain (forest) and tags, without heights. The code also has three copies of the trace/corner logic (`LineOfSight._is_clear`, `LineShape._step_blocked`, `MapMeasurer._sees`), which this milestone folds into one.

## Decisions (Q&A, 2026-12-17)

- **No heights.** A terrain type's sight effect is one of `CLEAR`, `BLOCKS`, `CONCEALS`. The unit `height` stat is removed.
- **High wall blocks** (impassable, `BLOCKS`). **Low wall stops blocking** (impassable, `CLEAR`: a see-through barricade).
- **Forest** (passable, `CONCEALS`): never blocks a line that passes through it. A unit whose **whole footprint** is on concealing cells can't see out and can't be seen, from outside **and** from inside the same forest. A unit partly in forest sees and is seen normally.
- **Units:** only units **hostile to the viewer** block (shooter and target excluded). Friendly units never block. Tags override the side rule: `blocks_sight` (blocks every viewer) and `never_blocks_sight` (blocks no one).
- **[Towering]** ignores line of sight both ways (its shots need none; shots at it need none, even in forest) but still blocks its foes' lines like any unit.
- **[Artillery]**: its own shots ignore line of sight; others still need line of sight to hit it.
- **Melee (range 1) ignores line of sight** (already true: `BasicAttack.profile_for` sets `requires_line_of_sight = not melee`; kept).

### My calls (correct me if wrong)

- **Exemptions are tags, rules check effect tags, not unit kinds** (tags.md). Hidden keyword tags `ignores_line_of_sight` (viewer needs no line) and `always_visible` (target needs no line). `towering` grants both; `artillery` grants `ignores_line_of_sight`. New exemptions are data.
- **Exempt means fully exempt:** an exemption also skips concealment (Artillery can hit a unit hidden in forest; a Towering unit in forest is visible).
- **`blocks_sight` beats `never_blocks_sight`** if a unit somehow has both (deterministic, documented).
- **The Titan becomes [Towering]**: the `titan` type tag grants `towering` (it fired over walls before at height 3; this keeps that role).
- **Flyers get no exception**: a hostile flyer blocks; a flyer fully over forest is hidden.
- **Forest move cost ×1** (only its sight rule was specified; change `forest.tres` to make it slow). ASCII `^` (letters are open ground in test maps).
- **Visual block height moves to the client** (`TerrainPalette.heights`, keyed by terrain id), as CLAUDE.md requires for visual mappings. Low wall stays 1 level, high wall 2, forest 1 (placeholder block).
- **Static API, not a service.** `LineOfSight` stays static like `Footprint`/`GridMath` (it is called from static `AttackTargeting.check` and from data Resources that have no services). Open/closed comes from the strategy objects (`SightBlockers`) and from tags, not from a registry.
- **Mapgen:** exposure and `max_sightline` count `BLOCKS` terrain only, via the shared pieces. No forest role in the generator this milestone (raised below).
- **File move:** `sim/combat/line_of_sight.gd` → `sim/sight/line_of_sight.gd` (move its `.uid` sidecar too).

### Issues raised (not built)

- **Forest in generated maps** needs a new `TerrainRole` and biome entry, and changes the golden maps (`GENERATOR_VERSION` 3). Separate follow-up.
- **The `line_of_sight` condition** (conditions-and-events.md §2) is still unimplemented; with `LineOfSight.can_see` it is one `Condition` class. Follow-up.
- **Ranged attack against an adjacent unit hidden in forest** is illegal while a melee attack is legal. That follows the rules as stated; say if adjacency should always count as seen.

## Global Constraints

- `sim/` pure (`RefCounted`/`Resource`), integer-only, no RNG used by line of sight, deterministic iteration (footprint cells row-major).
- Rules ask tags through `has_tag()` with constants from `SightTags`; every tag is defined in `data/tags/tag_catalog.tres`.
- Leak traps (CLAUDE.md): no own `class_name` inside instance methods; `SightBlockers` subclasses use bare `new(...)` in statics; no typed arrays of sim classes in Node scripts.
- Expected failures stay `OrderResult` codes (`NO_LINE_OF_SIGHT`); no `push_error` except unimplemented abstract methods.
- `--import` after adding/moving any `class_name` script; full GUT run (report the count, no "leaked" lines), changed test files alone with `-gselect`, and the `--verbose --quit-after 120` boot clean.
- Update design docs in the same change as code (Task 0 first, adjusted at the end if implementation changed anything).

## Review Focus

1. **Hypothetical anchor + concealment:** move-then-attack and `AttackPlanner` must judge concealment at the *planned* anchor, not the unit's current one (a ranged unit stepping fully into forest can't shoot; stepping out of it can). Test in Task 3.
2. **Multi-tile partial forest:** a 2x2 unit with 3 of 4 cells in forest is *not* concealed; with 4 of 4 it is. Test in Task 3.
3. **N sides:** a unit hostile to the viewer but allied to the target still blocks; a unit friendly to the viewer but hostile to the target does not. Test in Task 3.
4. **Corner rule stays one rule:** LoS, the line ability and mapgen exposure agree on a corner with both sides blocking (blocked) and one side blocking (clear). Test in Task 2.
5. **Resurrect on a corpse in forest** (`UnitTargeting` with `allow_corpses`, `requires_line_of_sight`): concealment is judged on the corpse's last cells, like range. Test in Task 3.

---

### Task 0: Spec first (docs)

- [ ] `attacks-and-damage.md` §3: rewrite. What blocks (BLOCKS terrain, hostile units, tag overrides), concealment (whole footprint on CONCEALS terrain; both directions; same forest included), exemptions (`ignores_line_of_sight`, `always_visible`; exempt skips concealment), tracing (unchanged: supercover, corner needs both sides, own footprints never block, any cell pair). Replace the height table with an example grid using `S T W w ^ E F`. Remove the §7 open questions on height and [Indirect_Fire] (answered).
- [ ] `combat-map.md` §3: `height` → `sight` (`clear`/`blocks`/`conceals`); validation (BLOCKS ⇒ impassable, CONCEALS ⇒ passable); the terrain table gains forest `^` and low wall becomes `clear`. §9: the new tags. §14: the demo map with its forest patch. §15: LoS summary line.
- [ ] `units-and-stats.md` §2.3: remove `height`. `tags.md`: add the six tags and their grants. `abilities.md` §5.1: the line stops at `blocks` terrain. `procedural-battle-maps.md`: exposure / sightline count line-of-sight-blocking terrain. `README.md` status line.

### Task 1: Terrain sight property

**Files:**
- Modify: `sim/data/terrain_def.gd`, `sim/grid/battle_grid.gd`, `data/terrain/{low_wall,high_wall}.tres`
- Create: `data/terrain/forest.tres`
- Modify: `tests/helpers/battle_builder.gd` (legend `^` forest), `tests/helpers/mapgen_fixtures.gd`, every `TerrainDef.create(..., height)` call in tests (`test_map_gen_data.gd`, `test_map_primitives.gd`, `test_ascii_map_parser.gd`, `test_terrain_def.gd`)
- Modify (client): `client/battle/terrain_palette.gd` (`heights: Dictionary[StringName, int]`, `height_for(id) -> int`, forest colour), `client/battle/board_view.gd` (reads `palette.height_for(terrain.id)`)
- Modify: `tools/generate_demo_content.gd` legend (`"^": forest.tres`)
- Test: `tests/sim/data/test_terrain_def.gd`, `tests/sim/grid/test_battle_grid.gd`

**Interfaces (Produces):**
- `TerrainDef.Sight { CLEAR, BLOCKS, CONCEALS }`, `@export var sight: Sight = Sight.CLEAR` (replaces `height`).
- `TerrainDef.create(p_id, p_passable, p_multiplier := 1, p_sight := Sight.CLEAR) -> TerrainDef`.
- `BattleGrid.blocks_sight(cell) -> bool` and `BattleGrid.conceals(cell) -> bool` (false off the board; cached in a `PackedByteArray` like `_passable`). `obstacle_height_at` is removed.

- [ ] **Step 1: Failing tests.** `test_terrain_def.gd`: `create(&"high_wall", false, 1, BLOCKS)` and `create(&"forest", true, 1, CONCEALS)` validate clean; passable + BLOCKS → error "blocking terrain must be impassable"; impassable + CONCEALS → error "concealing terrain must be passable". `test_battle_grid.gd`: replace `test_obstacle_height_comes_from_terrain_type` with `test_sight_comes_from_terrain_type` (W blocks, w and `.` don't, `^` conceals and doesn't block, off-board neither).
- [ ] **Step 2:** Run `-gselect=test_terrain_def.gd` and `test_battle_grid.gd`: FAIL.
- [ ] **Step 3:** Implement. `.tres`: high_wall `sight = 1`, low_wall drops `height`, forest `id=&"forest"`, passable, ×1, `sight = 2`. Client: heights `{low_wall: 1, high_wall: 2, forest: 1}`, default 0.
- [ ] **Step 4:** Keep the three old readers compiling with an interim `1 if grid.blocks_sight(cell) else 0` where they called `obstacle_height_at` (`LineOfSight`, `MapMeasurer`; `LineShape` goes through `LineOfSight`). Tasks 2–3 delete these shims.
- [ ] **Step 5:** `--import`; both files pass. Run the full suite and note which height-based LoS / line-shape tests now fail (expected; they are rewritten in Tasks 2–3). Nothing else may fail.

### Task 2: Shared geometry and blocker strategies (DRY the three traces)

**Files:**
- Create: `sim/sight/sight_line.gd` (`SightLine`, static), `sim/sight/sight_blockers.gd` (`SightBlockers`, abstract), `sim/sight/terrain_sight_blockers.gd` (`TerrainSightBlockers`)
- Modify: `sim/abilities/line_shape.gd` (uses `TerrainSightBlockers` + `SightLine.step_blocked`; no threshold), `sim/mapgen/map_measurer.gd` (`_sees` → `SightLine.is_clear` with `TerrainSightBlockers`; `max_sightline` uses `grid.blocks_sight`; drop `EXPOSURE_THRESHOLD`)
- Test: `tests/sim/sight/test_sight_line.gd` (new), `tests/sim/abilities/test_area_shapes.gd`, `tests/sim/mapgen/test_map_checks.gd`

**Interfaces (Produces):**
- `SightBlockers.blocks(cell: Vector2i) -> bool` (abstract; `push_error` if not overridden).
- `TerrainSightBlockers.create(grid: BattleGrid) -> TerrainSightBlockers`: `blocks` = `grid.blocks_sight(cell)`.
- `SightLine.is_clear(from: Vector2i, to: Vector2i, blockers: SightBlockers) -> bool`: `GridLine.trace(from, to)`; the two end cells never block; any other traced cell that blocks → false; a corner pair where both block → false.
- `SightLine.step_blocked(prev: Vector2i, cell: Vector2i, blockers: SightBlockers) -> bool`: `cell` blocks, or on a diagonal step both corner cells block (the same corner rule in walking form).

- [ ] **Step 1: Failing tests** `test_sight_line.gd` (with `TerrainSightBlockers` over `BattleBuilder` maps): open row clear; `S.W.T` blocked; `S.w.T` clear (low wall no longer blocks); `S.^.T` clear (forest never blocks a passing line); end cells on BLOCKS terrain don't block; corner with one blocked side clear, both sides blocked blocked; `step_blocked` agrees with `is_clear` on the two corner maps (Review Focus 4).
- [ ] **Step 2:** Update `test_area_shapes.gd`: delete `test_low_wall_does_not_stop_a_taller_user`; `test_low_wall_stops_a_1x1_user` → `test_low_wall_does_not_stop_a_line` (expects 4 cells); add `test_forest_does_not_stop_a_line`; high-wall and corner tests unchanged. `test_map_checks.gd`: add a map with a low-wall row whose exposure is 100 and `max_sightline` is unaffected by low walls.
- [ ] **Step 3:** Run these files: FAIL.
- [ ] **Step 4:** Implement; `--import`; files pass. Run `-gselect=test_map_presets.gd` and `test_map_sweep.gd`: goldens are expected unchanged (no shipped preset sets `max_sightline`; exposure is symmetric). If a golden changes, bump `MapGenerator.GENERATOR_VERSION` to 3, re-pin once, and record why.

### Task 3: Units, tags and the `LineOfSight` facade

**Files:**
- Move: `sim/combat/line_of_sight.gd` (+ `.uid`) → `sim/sight/line_of_sight.gd`, rewritten
- Create: `sim/sight/sight_tags.gd` (`SightTags` constants), `sim/sight/concealment.gd` (`Concealment`, static), `sim/sight/battle_sight_blockers.gd` (`BattleSightBlockers extends TerrainSightBlockers`), `sim/sight/sight_blocking.gd` (`SightBlocking`, static)
- Modify: `data/tags/tag_catalog.tres` (6 tags; `titan` grants `walker` + `towering`), `sim/combat/attack_targeting.gd`, `sim/abilities/unit_targeting.gd`
- Remove the `height` stat: `data/stats/stat_catalog.tres`, `sim/stats/stat_ids.gd` (`HEIGHT` and from `REQUIRED`), `tests/helpers/stat_fixtures.gd`, `tests/sim/stats/test_stat_registry.gd`, `tests/sim/units/test_unit_type_compiler.gd`
- Test: `tests/sim/sight/test_line_of_sight.gd` (moved from `tests/sim/combat/`, rewritten), `tests/sim/combat/test_attack_targeting.gd`, `tests/sim/combat/test_attack_planner.gd`, `tests/sim/abilities/test_ability_targeting.gd`

**Interfaces:**
- Consumes: Task 1 `BattleGrid.blocks_sight/conceals`; Task 2 `SightLine`, `SightBlockers`, `TerrainSightBlockers`.
- Produces:
  - `SightTags`: `IGNORES_LINE_OF_SIGHT := &"ignores_line_of_sight"`, `ALWAYS_VISIBLE := &"always_visible"`, `BLOCKS_SIGHT := &"blocks_sight"`, `NEVER_BLOCKS_SIGHT := &"never_blocks_sight"`. Catalog also defines `towering` (grants both exemption tags) and `artillery` (grants `ignores_line_of_sight`), category `keyword`, visible; the four effect tags hidden.
  - `SightBlocking.unit_blocks(state: BattleState, viewer: BattleUnit, occupant: BattleUnit) -> bool`: `BLOCKS_SIGHT` → true; else `NEVER_BLOCKS_SIGHT` → false; else `state.relations.is_hostile(viewer.side, occupant.side)`.
  - `BattleSightBlockers.create(state, viewer: BattleUnit, viewer_anchor: Vector2i, target: BattleUnit) -> BattleSightBlockers`: blocks if terrain blocks, or the occupant is neither viewer nor target and `SightBlocking.unit_blocks`. The viewer's footprint at `viewer_anchor` and the target's cells never block. Built once per `can_see` call.
  - `Concealment.is_concealed(grid: BattleGrid, anchor: Vector2i, size: int) -> bool`: every footprint cell `conceals`.
  - `LineOfSight.can_see(state, viewer: BattleUnit, viewer_anchor: Vector2i, target: BattleUnit) -> bool`, in order: viewer has `IGNORES_LINE_OF_SIGHT` or target has `ALWAYS_VISIBLE` → true; viewer concealed at `viewer_anchor` or target concealed at its anchor → false; true if any viewer cell × target cell `SightLine.is_clear`. `has_line`, `unit_height`, `height_blocks`, `terrain_blocks` are removed.
  - `AttackTargeting.check` and `UnitTargeting.check` call `LineOfSight.can_see` where they called `has_line`.

- [ ] **Step 1: Failing tests**, `test_line_of_sight.gd` (shooter is unit 1, target unit 2):
  - open clear; high wall blocks; low wall clear; forest between clear;
  - hostile unit between blocks; friendly unit between clear; hostile flyer between blocks;
  - N sides (Review Focus 3): side 3 unit between side 1 viewer and side 2 target, with 2 and 3 allied → blocks; viewer's ally that is hostile to the target → clear;
  - `blocks_sight` friendly unit blocks; `never_blocks_sight` hostile unit clear; both tags → blocks;
  - target fully in forest hidden; viewer fully in forest blind; both in the same forest, adjacent → blocked;
  - 2x2 target with 3/4 cells in forest visible, 4/4 hidden (Review Focus 2);
  - Towering viewer sees through a high wall and into forest; Towering target seen through a high wall; a Towering hostile unit between still blocks;
  - Artillery viewer sees through a wall and into forest; a viewer targeting Artillery behind a wall is blocked;
  - hypothetical anchor: viewer standing in forest, `viewer_anchor` outside → sees (Review Focus 1);
  - kept: corner rules, multi-tile "any pair", own cells never block.
- [ ] **Step 2: Update callers' tests:** `test_attack_targeting.gd` `test_ranged_needs_line_of_sight` uses a **hostile** blocker (side 2 at (2,0)); add `test_friendly_unit_does_not_block_a_shot`; keep `test_melee_ignores_line_of_sight` (high walls `W` in the corners instead of `w`). `test_attack_planner.gd`: add `test_planner_does_not_choose_a_fully_forested_anchor` (Review Focus 1). `test_ability_targeting.gd`: blocker in the LoS test becomes hostile if it isn't; add `test_corpse_in_forest_is_not_visible` (Review Focus 5); commander-ignores test unchanged.
- [ ] **Step 3:** Run those files: FAIL.
- [ ] **Step 4:** Implement, move the file, remove the `height` stat; `--import`; files pass; then the full suite (catches stray `HEIGHT`/`has_line` users, e.g. `test_generated_scenario.gd` → `can_see`).

### Task 4: Demo content and sandbox

**Files:** `tools/generate_demo_content.gd` (map rows 0–1: `^^^` at x=12–14), regenerated `data/maps/demo_battle_map.tres`, `tests/sim/data/test_demo_content.gd`, `data/tags/tag_catalog.tres` (done in Task 3).

- [ ] **Step 1: Failing tests** in `test_demo_content.gd`: `test_wall_gaps_are_at_x3_and_x9` asserts `blocks_sight((4,5))` instead of height 2; add `test_forest_patch_conceals` ((12,0)…(14,1)); add `test_titan_is_towering` (`has_tag(&"towering")` and `&"ignores_line_of_sight"`).
- [ ] **Step 2:** FAIL → regenerate with `-s res://tools/generate_demo_content.gd` → PASS. Check no unit start or objective site moved (sites A (2,3), B (9,6), C (14,10) untouched).
- [ ] **Step 3:** Manual sandbox check (run the client): forest renders; a side-1 ranged unit can't target a unit fully in the forest; the Titan targets past the wall.

### Task 5: CLAUDE.md and verification

- [ ] CLAUDE.md: replace the "Line of sight: `LineOfSight` (grid math only…)" bullet with: `sim/sight/` is the only line-of-sight code; `LineOfSight.can_see` (exemption tags → concealment → `SightLine` over `BattleSightBlockers`); terrain `sight` (`CLEAR`/`BLOCKS`/`CONCEALS`); only hostile units block unless `blocks_sight`/`never_blocks_sight`; new blocking behaviour is a tag or a `SightBlockers` subclass, never a copy of the trace. Remove the `height` stat mention.
- [ ] Re-read Task 0 docs against the final code; fix drift.
- [ ] Verification: `--import`; full GUT suite green with the test count and no "leaked" lines; `-gselect` each new/changed test file alone; `--headless --verbose --quit-after 120` boot clean; `mapgen_preview.gd --preset=open --seeds=1..3` still runs; `grep` finds no `obstacle_height_at`, `StatIds.HEIGHT`, `has_line(`, `terrain_blocks(` left.

---

## Execution: subagents or native

**Recommendation: native (superpowers:executing-plans), with one fresh opus reviewer over the whole diff at the end (superpowers:requesting-code-review).**

- **The tasks are a strict chain** (1 → 2 → 3 → 4) on shared, small interfaces (`TerrainDef.Sight`, `BattleGrid.blocks_sight`, `SightBlockers`). A fresh subagent per task would re-read CLAUDE.md, the three design docs and the same five files each time; that context is already loaded here.
- **The size is small:** about 8 new small files, ~20 modified, most of them mechanical migrations (the `TerrainDef.create` signature, test maps). Roughly a quarter of M9.
- **The risk is rules, not volume.** A wrong reading of concealment or the side rule would be pinned into tests, and per-task review would mostly re-check the same rule. One final reviewer with the Decisions and Review Focus in hand catches that at a fraction of the cost.
- **Subagent-driven would be the better choice** if this session is near compaction when execution starts, or if you want each task gated before the next (then: sonnet for Tasks 1, 2 and 4, opus for Task 3, Tasks 0 and 5 native).
