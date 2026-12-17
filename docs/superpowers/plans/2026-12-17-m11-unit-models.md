# M11: Unit model integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (recommended, see the last section) or superpowers:subagent-driven-development. Use superpowers:test-driven-development for every step marked TDD, superpowers:systematic-debugging on any unexpected failure, superpowers:verification-before-completion before claiming a task done. Steps use checkboxes. **No commits:** the user commits; "commit" means leave the work in the working tree. At execution start, copy this plan to `docs/superpowers/plans/2026-12-17-m11-unit-models.md`.

**Goal:** Real 3D unit models on the battle board: a faction/family content layout, one generic event-driven animation pipeline (models and placeholder blocks behind the same interface), and the first model (Empire Magi Noviate) imported through a repeatable, Android-budgeted Compatibility-renderer pipeline.

**Architecture:** Rules data and visuals are split by the existing rule (visual mappings live in `client/`, keyed by the data id). Content is nested `<faction>/<family>/<id>`, found by one recursive `ContentIndex`. On the client, a `UnitVisualDef` (data) maps *semantic actions* (idle, move, attack, hit, death...) to clips; `ClipResolver` (pure) picks a clip with fallbacks; a `UnitFigure` (abstract Node3D) has two interchangeable implementations, `ModelFigure` (AnimationPlayer) and `BlockFigure` (today's box); per-event `EventAnimation` strategies choreograph figures from `BattleEvent`s and are registered on the existing `BattleEventPlayer`. Import is a thin `EditorScenePostImport` over testable `MeshyImportRules`.

**Tech stack:** Godot 4.7.2, GDScript, GUT 9.7.1, Compatibility renderer (`gl_compatibility`).

**Spec:** this plan's *Decisions* section (Q&A 2026-12-17); `CLAUDE.md` (architecture, leak traps); `docs/factions/empire.md`.

## Context

Units are coloured boxes built inside `client/battle/units_view.gd` (`_make_unit`), and all their animations (tweens) are hard-coded in that same file. The first Meshy model has arrived (`raw_assets/f0_empire/units/t2_magi_noviate.glb`, not the `f0_empire_units/..._glb` path in the request). Its contents: 4,133 triangles and 3,363 vertices, one skinned mesh (21 bones, `SmartRigArmature`), one double-sided material with a 2048² PNG (4 MB), metallic 0, 1.9 units tall with the pivot at the feet, and 7 clips: `Running` 0.63 s, `Walking` 1.03 s, `Casual_Walk` 4.17 s, `Hit_Reaction_1` 1.2 s, `Idle_12` 6.0 s, `Strangled_and_Fall_Forward` 9.33 s, `Talk_with_Right_Hand_Open` 3.73 s. It uses no glTF extensions. The project already uses the Compatibility renderer (`project.godot`: `renderer/rendering_method="gl_compatibility"`), but CLAUDE.md still says "Mobile renderer". Unit data is flat (`data/units/*.tres`), and 9 files hard-code `res://data/units/<id>.tres` paths.

## Decisions (Q&A, 2026-12-17)

- **Nested everywhere:** `data/units/<faction>/<family>/<id>.tres`, `client/units/visuals/<faction>/<family>/<id>.tres`, `assets/units/<faction>/<family>/<id>.glb` (+ extracted texture). A **family** = a base unit + its upgrades (`parent` chain), in one folder. Demo units move to `data/units/demo/<family>/`. No faction/family fields on `UnitDef`.
- **Magi Noviate:** ranged caster placeholder (1x1, range 4, stats near the trooper), **no abilities**. Her attack plays `Talk_with_Right_Hand_Open` and fires a magic bolt. Placed in the demo sandbox scenario. Stats are marked placeholder in `empire.md`.
- **Death:** played at about 1.5 s (per-clip speed and section in data), then the figure holds the last frame until its view is removed.
- **Side colour:** a coloured base ring under every unit, sized to the footprint. The model keeps its own textures.
- **Compat pass:** Android budget (texture ≤ 1024², VRAM compression including ETC2/ASTC, single-sided), a **repeatable import pipeline**, and updates to **CLAUDE.md**.
- **Scale:** chunky, a 1x1 infantry is **1.3 units tall** (the cell is 1.0).
- **Scope:** only the Magi Noviate family. No placeholder folders or data for other Empire families.

### My calls (correct me if wrong)

- **Code vs data in client:** scripts in `client/units/`, visual data in `client/units/visuals/<faction>/<family>/`. This separates code from content inside the layout you chose.
- **Faction folder names:** real factions `f<N>_<name>` (as in `raw_assets`); family folders `t<tier>_<base_id>` (`t2_magi_noviate`); demo families have no tier (`demo/trooper/`). The family invariant (tested): a family folder with its `t<N>_` prefix stripped is the base unit's id, the base has no `parent`, and every other unit in the folder descends from the base.
- **Unit ids drop the tier:** `magi_noviate` (the file-name = id rule stays).
- **Upgrades inherit visuals:** a unit with no visual def uses its nearest ancestor's (walks `UnitDef.parent`). With none at all, it gets a `BlockFigure`.
- **Semantic actions + fallbacks** live in one table (`UnitAction.FALLBACK`): `attack_melee`/`attack_ranged`/`cast` → `attack`. The Magi maps only `attack`.
- **Choreography lives in animations, figures only report timing:** generic effects (melee lunge, projectile, damage popup, squash on death when there is no clip) stay in the `EventAnimation`s, so `BlockFigure` and `ModelFigure` are interchangeable (Liskov). A figure returns a `FigureTiming` (duration, impact). Zero means "no clip", and the animation applies its generic fallback.
- **One figure per stack**, with the count on the label (as now). Models face the board centre at build time and turn toward move steps and targets.
- **Asset copy:** `raw_assets/` stays the untouched Meshy archive. The project copy is `godot_files/assets/units/f0_empire/t2_magi_noviate/magi_noviate.glb`. Reduction happens in import settings (texture size limit), not in Blender: 4.1k triangles is already within budget.
- **Budgets (tested):** ≤ 6,000 triangles × size² per unit model, textures ≤ 1024².
- **Acyclic scripts:** `UnitsView` never references animation classes. `UnitEventAnimations.register(player, view)` is called by the sandbox (`BattleSandbox → UnitEventAnimations → *Animation → UnitsView`).
- **`ResourceLoader.list_directory`** (not `DirAccess`), so the scan also works in exported builds (`.remap`).

## Global Constraints

- Godot 4.7.2 console exe `D:\army\core\Godot_v4.7.2-stable_win64_console.exe`. Run `--import` after any new `class_name`.
- Compatibility renderer only: no Forward+/Mobile-only features. Touch-first: no hover-only feedback.
- Leak traps (CLAUDE.md): no own `class_name` inside instance methods; bare `new()` in static constructors of subclasses; untyped `Array` for sim classes inside Node scripts; acyclic script references.
- `sim/` stays free of Nodes. Client code never mutates `BattleState`.
- Expected failures are values (`SimResult`), never `push_error` (GUT fails on it).
- Deterministic order: sort file lists, and sort `StringName`s by `String(...)`.
- Existing client tests (`tests/client/*`) wait fixed times (`wait_seconds(1.5)`), so **block-figure timings must stay as they are**.

## Review Focus

1. **Death while another clip plays** (hit reaction, then `unit_died` immediately): the death pose must win and must never snap back to idle. Test in Task 3.
2. **A visual def naming a clip the model lacks** (typo, re-exported model): fall back, then return zero timing. No hang, no `push_error`. Tests in Tasks 2 and 3, plus the data check in Task 5.
3. **An upgrade with no own visual / a unit with no visual at all:** inherit the base's visual, or get a block. Test in Task 2.
4. **Revive after the view was freed:** the figure is rebuilt from the corpse's type through the same factory. Test in Task 4.
5. **Exported builds list `*.tres.remap`:** `ContentIndex` must use `ResourceLoader.list_directory` and ignore `.uid`/`.import`. Test in Task 1 (ignores sidecars, recursive, sorted).
6. *(Extra)* `face()` toward the figure's own position (zero vector) must not raise a `look_at` error. Test in Task 3.

---

### Task 0: Setup and baseline

- [ ] Copy this plan to `docs/superpowers/plans/2026-12-17-m11-unit-models.md`.
- [ ] Run all tests. Record the total and the pass count (expected: all pass). Record the `--verbose --quit-after 120` leak-warning baseline.

### Task 1: Faction/family layout + `ContentIndex` (prep work)

**Files:**
- Create: `sim/data/content_index.gd`, `tests/sim/data/test_content_index.gd`, `tests/fixtures/content/a/b/one.tres`, `tests/fixtures/content/a/two.tres` (minimal `Resource`s), `tests/helpers/test_content.gd`
- Move (with `.uid` sidecars; fix `ext_resource` paths): `data/units/{trooper,veteran_trooper}.tres` → `data/units/demo/trooper/`, `walker` → `demo/walker/`, `gunship` → `demo/gunship/`, `titan` → `demo/titan/`
- Modify: `data/units/demo/trooper/veteran_trooper.tres` (the parent path), `tools/generate_demo_content.gd` (lookup by id), `tests/sim/data/test_data_integrity.gd`, and the 6 test files that `load("res://data/units/...")`, then regenerate `data/scenarios/demo_sandbox.tres`
- Docs: `docs/design/units-and-stats.md`, a short new section **Unit families** (base + upgrades via `parent`, one folder per family, file layout)

**Interfaces (produces):**
- `ContentIndex.files(root: String, extension := ".tres") -> PackedStringArray`: recursive, sorted full `res://` paths. Uses `ResourceLoader.list_directory`, strips `.remap`, skips `.uid`/`.import`.
- `ContentIndex.paths_by_stem(root: String, extension := ".tres") -> SimResult`: value is a `Dictionary[StringName, String]` (file stem → path). Fails on a duplicate stem, with both paths in the error.
- `TestContent.unit_def(id: StringName) -> UnitDef` (tests/helpers): looks the id up through `ContentIndex.paths_by_stem("res://data/units/")`.
- `UNITS_ROOT := "res://data/units/"` constant on `ContentIndex`.

Steps (TDD for `ContentIndex`):
- [ ] Write `test_content_index.gd`: `test_files_are_recursive_and_sorted` (expects `[.../a/b/one.tres, .../a/two.tres]` in that order), `test_sidecar_files_are_ignored` (no `.uid`/`.import` entries), `test_paths_by_stem` (`&"one"` → `.../a/b/one.tres`), `test_duplicate_stem_fails` (add a fixture `tests/fixtures/content_dup/x/same.tres` + `y/same.tres`; `is_ok()` false, the error mentions both paths), `test_missing_root_is_empty`.
- [ ] Run `-gselect=test_content_index.gd`. Expected: parse failure / FAIL (no class).
- [ ] Implement `content_index.gd` (static, `RefCounted`). `--import`, then rerun: PASS.
- [ ] Extend `test_data_integrity.gd`: unit and commander scans use `ContentIndex.files`. Add `test_unit_files_follow_family_layout`: every unit path is exactly `UNITS_ROOT/<faction>/<family>/<id>.tres`; the family folder minus the `^t\d+_` prefix names an existing unit whose `parent == null`; every unit in the folder reaches that base through `parent`. Run it: FAIL (flat layout).
- [ ] Move the files and fix paths. Replace hard-coded loads with `TestContent.unit_def(&"<id>")`. In `generate_demo_content.gd`, resolve `PLACEMENTS` ids through `ContentIndex.paths_by_stem`. Run `--import`, then the demo-content tool, then all tests: PASS, with the same count as the baseline + the new tests.
- [ ] Grep that no `res://data/units/<id>.tres` literal remains outside `.tres` files. Run each changed test file with `-gselect` (leak check).

### Task 2: Animation data model (pure, TDD)

**Files:**
- Create in `client/units/`: `unit_action.gd`, `clip_spec.gd`, `unit_visual_def.gd`, `clip_resolver.gd`, `unit_visual_catalog.gd`
- Test: `tests/client/units/test_clip_spec.gd`, `test_clip_resolver.gd`, `test_unit_visual_catalog.gd`

**Interfaces (produces):**
- `UnitAction` (constants): `IDLE &"idle"`, `MOVE &"move"`, `ATTACK &"attack"`, `ATTACK_MELEE &"attack_melee"`, `ATTACK_RANGED &"attack_ranged"`, `CAST &"cast"`, `HIT &"hit"`, `DEATH &"death"`, `REVIVE &"revive"`; `const FALLBACK := {ATTACK_MELEE: ATTACK, ATTACK_RANGED: ATTACK, CAST: ATTACK}`; `static func chain(action: StringName) -> Array[StringName]` (the action, then its fallbacks).
- `ClipSpec extends Resource`: `@export clip: StringName`, `speed: float = 1.0`, `from_seconds: float = 0.0`, `to_seconds: float = -1.0` (−1 = clip end), `loop: bool = false`, `impact: float = 0.5` (fraction of the played span at which the hit lands), `wait: float = 1.0` (fraction of the played span that event playback awaits). `func played_seconds(clip_length: float) -> float`; `func end_seconds(clip_length: float) -> float`.
- `UnitVisualDef extends Resource`: `@export unit_id: StringName`, `scene: PackedScene`, `height: float = 1.3`, `yaw_degrees: float = 0.0` (forward correction), `clips: Dictionary[StringName, ClipSpec]`, `projectile_color: Color`.
- `ClipResolver.resolve(def: UnitVisualDef, action: StringName, available: PackedStringArray) -> ClipSpec`: the first spec along `UnitAction.chain` whose `clip` is in `available`, else `null`. A null def gives null.
- `UnitVisualCatalog`: `static func from_defs(defs: Array) -> SimResult` (fails on duplicate `unit_id`); `static func load_default() -> UnitVisualCatalog` (scans `VISUALS_ROOT := "res://client/units/visuals/"` with `ContentIndex.files`; `push_error` + null if invalid, like `RulesData.load_default`); `func visual_for(def: UnitDef) -> UnitVisualDef` (walks `parent`); `func ids() -> Array[StringName]` (sorted by `String`).

Steps:
- [ ] Tests first:
  - `test_clip_spec`: `played_seconds(9.33)` with defaults → 9.33; `{from 2, to 8, speed 4}` → 1.5; `to −1, speed 2` on 3.73 → 1.865.
  - `test_clip_resolver`: a direct hit; `attack_ranged` → the `attack` spec; `cast` → the `attack` spec; no `attack` → null; a spec whose clip is missing from `available` → treated as absent (falls through; null at the end); null def → null.
  - `test_unit_visual_catalog`: lookup by id; an upgrade (child `UnitDef` with `parent`) gets its base's visual; an own visual overrides the base's; no visual anywhere → null; a duplicate `unit_id` → `from_defs` fails.
- [ ] Run: FAIL. Implement the five scripts. `--import`, rerun: PASS. Run each file with `-gselect`.

### Task 3: Figures and the per-unit view

**Files:**
- Create in `client/units/`: `figure_timing.gd`, `unit_figure.gd`, `block_figure.gd`, `model_figure.gd`, `unit_view.gd`, `figure_factory.gd`
- Test helpers: `tests/helpers/fake_model.gd` (builds a `PackedScene`: `Node3D` root, a `MeshInstance3D` with a `BoxMesh` 2.0 tall, and an `AnimationPlayer` with empty `Animation`s of given lengths; owners set before `pack`), `tests/helpers/fake_figure.gd` (a `UnitFigure` that records calls and returns a fixed `FigureTiming(0.05, 0.02)`)
- Test: `tests/client/units/test_model_figure.gd`, `test_block_figure.gd`, `test_unit_view.gd`

**Interfaces (produces):**
- `FigureTiming extends RefCounted`: `duration: float`, `impact: float`; `static func none() -> FigureTiming`; `func is_none() -> bool`.
- `UnitFigure extends Node3D` (abstract; base methods `push_error` "not overridden" where meaningful): `func play(action: StringName) -> FigureTiming`; `func set_moving(moving: bool) -> void`; `func top_height() -> float`.
- `BlockFigure.create(size: int, color: Color, lift: float) -> BlockFigure`: today's box (same dimensions: `body_height = 0.45 + 0.25*size`, width `size*0.7`). `play` always returns `none()`.
- `ModelFigure.create(def: UnitVisualDef) -> ModelFigure`: instantiates `def.scene`, finds the first `AnimationPlayer`, scales uniformly with `static func fit_scale(model_height: float, target_height: float) -> float` (≤ 0 → 1.0; the model height comes from the merged `MeshInstance3D` AABBs), applies `yaw_degrees`. `play` resolves through `ClipResolver` and uses `AnimationPlayer.play_section(clip, from, end, -1, speed)`. When a non-looping, non-death clip finishes, it returns to `IDLE`. After `DEATH` it holds (a `_dead` flag; later calls are ignored). `set_moving` toggles `MOVE`/`IDLE`.
- `UnitView extends Node3D`: `static func create(figure: UnitFigure, size: int, side_color: Color) -> UnitView`. Children: the figure, a base ring (flat `TorusMesh`, unshaded, side colour, inner/outer radius ≈ `size*0.38`/`size*0.46`, y 0.02), and a `Label3D` at `figure.top_height() + 0.35` with the current label style. Methods: `figure() -> UnitFigure`, `set_label(text: String)`, `face(world_point: Vector3)` (yaw-only on the figure; no-op when the horizontal distance is < 0.001).
- `FigureFactory extends RefCounted`: `func make(unit: BattleUnit) -> UnitFigure`. The default implementation is built with `(catalog: UnitVisualCatalog)`: `ModelFigure` when `catalog.visual_for(unit.type.definition as UnitDef)` exists (`ActorType.definition` holds the source def, so the `parent` walk works), otherwise a `BlockFigure` (with the flying lift as now).

Steps:
- [ ] Tests first:
  - `test_model_figure`, with `FakeModel.build({"Idle": 2.0, "Atk": 1.0, "Die": 4.0, "Run": 0.5})` and a def mapping idle / attack (speed 2) / death (to 2.0) / move (loop):
    - `fit_scale(2.0, 1.3) == 0.65`; the figure's AABB height ≈ 1.3.
    - After creation the current animation is `Idle`.
    - `play(ATTACK_RANGED)` plays `Atk`, `duration == 0.5`, `impact == 0.25`; after `wait_seconds(0.6)` the current animation is `Idle`.
    - `play(HIT)` (unmapped) returns `is_none()`, and the current animation is unchanged.
    - **Review focus 1:** `play(ATTACK)`, then `play(DEATH)` at once; after 2.5 s the current animation is still `Die` and nothing has returned to idle.
    - **Review focus 2:** a def naming the clip `Missing` for attack → `play(ATTACK)` returns none, and no error is logged.
    - `set_moving(true)` → `Run`; `false` → `Idle`.
  - `test_block_figure`: `play(...)` returns none for every action; `top_height()` per size matches the old label height.
  - `test_unit_view`: the ring colour equals the side colour; the label text is set; **review focus 6:** `face(own global position)` raises no error, and `face(+X point)` turns the figure, not the ring.
- [ ] Run: FAIL. Implement. `--import`, rerun: PASS. Run each file with `-gselect` (Node leak check).

### Task 4: Event animations (the generic pipeline) + `UnitsView` as stage

**Files:**
- Create in `client/units/animations/`: `event_animation.gd` (base), `move_animation.gd`, `attack_animation.gd`, `damage_animation.gd`, `health_animation.gd`, `death_animation.gd`, `revive_animation.gd`, `ability_animation.gd`, `unit_event_animations.gd` (registrar)
- Modify: `client/battle/units_view.gd` (it becomes the stage; all tween code moves out), `client/battle/battle_sandbox.gd` (composition root: load the catalog, build the factory, call the registrar)
- Test: `tests/client/units/test_unit_event_animations.gd`; the existing `tests/client/*` act as a regression net

**Interfaces:**
- Consumes: Task 3 (`UnitView`, `UnitFigure`, `FigureTiming`, `FigureFactory`).
- `UnitsView` (stage API): `build(state: BattleState, palette: SidePalette, factory: FigureFactory) -> void`; `add_unit(unit: BattleUnit, anchor := NO_ANCHOR, count := -1) -> UnitView`; `has_unit(id: int) -> bool`; `view(id: int) -> UnitView`; `take_view(id: int) -> UnitView` (removes it from the map; the caller frees it); `position_for(id: int, anchor: Vector2i) -> Vector3`; `label_text(id: int, count: int) -> String`; `spawn(node: Node3D) -> void`; `wait(seconds: float) -> Signal`; `state() -> BattleState`. Keep `has_unit` (used by tests). Drop `register_animations` (the registrar replaces it). Each built unit view faces `BoardCoords.board_center`.
- `EventAnimation extends RefCounted`: `_init(stage: UnitsView)`; `func event_type() -> StringName` (abstract); `func play(event: BattleEvent) -> void` (abstract coroutine).
- `UnitEventAnimations.register(player: BattleEventPlayer, stage: UnitsView) -> void`: registers every animation's `play` under its `event_type()`. Adding an animation means one class plus one line here.
- Behaviour (the constants move from `UnitsView` unchanged: `STEP_SECONDS`, `LUNGE_*`, `SHOT_SECONDS`, `POPUP_SECONDS`, `DEATH_SECONDS`, `PULSE_SECONDS`):
  - **Move:** `set_moving(true)`; per step, `face(next)` and tween the position; then `set_moving(false)`.
  - **Attack:** the attacker faces the target, then `play(ATTACK_MELEE or ATTACK_RANGED)`, then waits `timing.impact` (0 for none). Melee: the same lunge tween as now. Ranged: a projectile in `visual.projectile_color` (default `Color(1, 0.9, 0.4)`) flies over `SHOT_SECONDS`. Then wait for the rest of `duration × wait`.
  - **Damage:** the target plays `HIT` (not awaited); popup as now.
  - **Health:** label update.
  - **Death:** `take_view`; `timing = play(DEATH)`; if none, the squash tween as now; else await `timing.duration`, then hold 0.4 s; then `queue_free`.
  - **Revive:** as now (rebuilt from the unit or the corpse via the stage/factory), scale-up tween, then `play(REVIVE)` if it resolves.
  - **Ability:** the caster faces the target cell or unit and plays `CAST` (not awaited past the impact); the area flash as now.

Steps:
- [ ] Tests first, with a `BattleBuilder` state and a factory returning `FakeFigure` (records `play`/`set_moving` calls):
  - `test_move_toggles_locomotion_and_ends_on_path_end`: calls `[set_moving(true), set_moving(false)]`; the final position is `position_for(id, last)`.
  - `test_ranged_attack_plays_ranged_action_and_spawns_projectile`: the attacker recorded `attack_ranged`; the stage has no leftover projectile after the await.
  - `test_melee_attack_returns_home`: `attack_melee`; the position after the await equals the start.
  - `test_damage_plays_hit`.
  - `test_death_with_clip_frees_view`: `has_unit` false right away; the node is freed after the await.
  - `test_death_without_clip_uses_squash`: `FakeFigure` returns none; the node's scale y reaches 0.05 before it is freed.
  - **Review focus 4:** `test_revive_rebuilds_view_from_corpse`.
  - `test_ability_plays_cast_on_caster`.
  - `test_registrar_covers_unit_events`: after `register`, `has_handler` is true for `unit_moved`, `attack`, `damage_dealt`, `unit_health_changed`, `unit_died`, `unit_revived`, `ability_used`.
- [ ] Run: FAIL. Implement the animations, slim down `UnitsView`, wire `battle_sandbox.gd`. `--import`, then all tests: PASS. The existing client tests are green without changes; if one fails, a block-figure timing changed, so fix the code, not the test.
- [ ] `--verbose --quit-after 120`: no new leak warnings compared with Task 0 (watch `UnitsView` ↔ animations cycles).

### Task 5: Repeatable import pipeline + Compatibility/Android budget

**Files:**
- Create: `tools/import/meshy_import_rules.gd` (`RefCounted`, testable), `tools/import/meshy_unit_import.gd` (`@tool extends EditorScenePostImport`; `_post_import(scene)` calls `MeshyImportRules.apply(scene)` and returns the scene), `tests/tools/test_meshy_import_rules.gd`
- Add the asset: `godot_files/assets/units/f0_empire/t2_magi_noviate/magi_noviate.glb` (copied from `raw_assets/f0_empire/units/t2_magi_noviate.glb`) + its `.import`
- Modify: `project.godot`, adding `rendering/textures/vram_compression/import_etc2_astc=true` under `[rendering]`. Edit by hand, keep the INI format, and change nothing else.
- Test (data checks, shipped content): `tests/client/units/test_unit_visual_data.gd` (written here, filled in for real content in Task 6)

**Interfaces (produces):**
- `MeshyImportRules`: `const LOOP_PREFIXES := ["Idle", "Walk", "Running", "Run", "Casual_Walk"]`; `static func should_loop(clip_name: String) -> bool`; `static func apply(root: Node) -> void`. `apply` sets `loop_mode = LOOP_LINEAR` on looping clips in every `AnimationPlayer` library and `cull_mode = CULL_BACK` on every `BaseMaterial3D` surface material (Meshy exports everything double-sided).
- Required `.import` settings for every unit `.glb` (checked by the test, so a new model can't skip them): `import_script/path="res://tools/import/meshy_unit_import.gd"`, `gltf/embedded_image_handling=1` (extract textures), `meshes/generate_lods=true`, `skins/use_named_skins=true`. Each extracted texture's `.import`: `compress/mode=2` (VRAM Compressed), `process/size_limit=1024`, `mipmaps/generate=true`.

Steps:
- [ ] Tests first, `test_meshy_import_rules`: `should_loop("Idle_12")`, `should_loop("Running")`, `should_loop("Casual_Walk")` are true; `should_loop("Hit_Reaction_1")` and `should_loop("Strangled_and_Fall_Forward")` are false. `apply` on a code-built tree (AnimationPlayer with `Idle_12` + `Hit_Reaction_1`, a mesh with a double-sided material) → loop modes and `CULL_BACK` set. Run: FAIL. Implement. PASS. If `.gutconfig.json` dirs don't cover `tests/tools/`, add it there.
- [ ] Copy the glb, then `--import` once to create its `.import`. Set the settings above (editor Advanced Import, or edit the `.import` by hand), `--import` again, and confirm the extracted texture appears next to the glb. Set its `.import` values and re-import.
- [ ] Write `test_unit_visual_data` checks that run over every `.glb` under `res://assets/units/` (via `ContentIndex.files(root, ".glb")`): the import settings above are present (read with `ConfigFile`); the loaded scene's triangle count ≤ `6000 × size²` (size from the unit owning the visual, or 1 for an unowned model); every texture ≤ 1024 on its larger side; looping clips loop and non-looping clips don't.
- [ ] Run: PASS. Headless boot shows no import errors in the log.

### Task 6: Magi Noviate (data + visual) in the sandbox

**Files:**
- Create: `data/units/f0_empire/t2_magi_noviate/magi_noviate.tres` (`UnitDef`: `display_name "Magi Noviate"`, stats `attack 3, attack_range 4, defence 1, hp 8, movement 4, speed 5`, tags `[infantry, human]`, ground, no abilities), `client/units/visuals/f0_empire/t2_magi_noviate/magi_noviate.tres` (`UnitVisualDef`: `height 1.3`, `projectile_color` a warm magenta/brass bolt; clips `idle → Idle_12 loop`, `move → Running loop` (speed tuned so the stride matches 0.12 s/tile), `attack → Talk_with_Right_Hand_Open` (section and speed tuned to ≈ 1.2 s, impact at the hand-open moment), `hit → Hit_Reaction_1` (wait 0.3), `death → Strangled_and_Fall_Forward` (section/speed tuned to ≈ 1.5 s total, ending on the floor))
- Modify: `tools/generate_demo_content.gd` (append the Magi to `PLACEMENTS` last, on side 0, on a free open cell in that side's deployment area; appending keeps the existing unit ids), then regenerate `demo_sandbox.tres`; `docs/factions/empire.md` (the Magi Noviate entry in its `Name|Description|Role|Tags|Abilities` format, marked **placeholder stats**)
- Test: extend `test_unit_visual_data.gd`: every visual's `unit_id` is a unit id from `ContentIndex.paths_by_stem(UNITS_ROOT)`; each visual resolves `IDLE` and `DEATH`; every `ClipSpec.clip` exists in its scene (**review focus 2** for shipped data); `speed > 0`; the death `played_seconds` is between 1.0 and 2.0; the visual path mirrors the unit path (`.../visuals/<faction>/<family>/<id>.tres`).

Steps:
- [ ] Write the data tests. Run: FAIL (no Magi yet).
- [ ] Add the unit and visual data, `--import`, then regenerate demo content. Run all tests: PASS (the integrity test compiles the new unit, and the family invariant holds).
- [ ] Manual visual check (user in the loop): `godot --path godot_files`. Confirm she stands about 1.3 tall on her ring, faces the board, idles, runs along paths, plays the talk-hand attack and fires a bolt, flinches on hit, and dies in about 1.5 s and stays down. Lighting/skinning look right in Compatibility. Tune only `ClipSpec` numbers / `yaw_degrees` / `height` in the visual `.tres`. Ask the user to confirm the look.

### Task 7: Docs and final verification

**Files:** `CLAUDE.md`; new `docs/art/unit-models.md`; `docs/design/README.md` (no new rule doc; mention the unit families section)

- [ ] CLAUDE.md:
  - **Platforms:** "Compatibility renderer (`gl_compatibility`) on every platform", replacing the stale Mobile/D3D12 line, plus the ETC2/ASTC setting.
  - **Layout:** the `<faction>/<family>/<id>` convention for `data/units`, `client/units/visuals` and `assets/units`; `ContentIndex` as the only directory scan.
  - **New section "Unit visuals and animation"** (client): `UnitVisualDef` / `ClipSpec` / `UnitAction` fallbacks, `UnitFigure` (Model/Block), `FigureFactory`, `EventAnimation` + `UnitEventAnimations.register` ("a new animated event is one class and one line"), and the rule that figures only report timing while generic effects live in animations.
  - **Assets:** the import pipeline and budgets.
  - **Tests:** `TestContent.unit_def`, `FakeModel`, `FakeFigure`.
- [ ] `docs/art/unit-models.md` (an artist/dev checklist): Meshy export → `raw_assets/<faction>/units/` → copy to `assets/units/<faction>/<family>/<id>.glb` → set the import settings (list) → create the visual def (clip map, height, yaw) → run `test_unit_visual_data` → check in the sandbox.
- [ ] Final: `--import`; all tests (the count equals baseline + new, 0 failures); each new test file with `-gselect`; `--verbose --quit-after 120` with no new leak warnings; headless boot. Then superpowers:requesting-code-review (one fresh reviewer over the whole diff).

## Verification (end-to-end)

1. `$g --headless --path godot_files --import`
2. `$g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`: all pass; the summary count matches the expected count.
3. `-gselect=` each of: `test_content_index.gd`, `test_clip_spec.gd`, `test_clip_resolver.gd`, `test_unit_visual_catalog.gd`, `test_model_figure.gd`, `test_block_figure.gd`, `test_unit_view.gd`, `test_unit_event_animations.gd`, `test_meshy_import_rules.gd`, `test_unit_visual_data.gd`, `test_data_integrity.gd`.
4. `$g --headless --path godot_files --verbose --quit-after 120`: no "leaked at exit".
5. `$g --path godot_files`: the sandbox shows the Magi model with the side ring and plays every action; the other units are still blocks with rings. Generate a random map: she deploys and animates there too.
6. Android on-device check isn't possible yet (no export presets). The budgets are enforced by `test_unit_visual_data` instead.

## Execution: subagents or native?

**Recommendation: native** (superpowers:executing-plans in this session), plus **one fresh reviewer subagent** over the whole branch at the end (Task 7).

Why:
- **Tight sequential coupling.** Tasks 2→3→4 pass types to each other (`ClipSpec` → `ModelFigure` → `EventAnimation`). A fresh subagent per task would re-read CLAUDE.md, the leak traps and the previous tasks' interfaces each time, which is the expensive path and risks name drift.
- **A shared Godot cache.** Every task needs `--import` and full GUT runs on the one `.godot/` cache. Parallel agents in the same tree would race on it, and worktrees would each need a full re-import. That leaves little real parallelism (only Task 5's import rules are independent of 2–4, and that's a small task).
- **User-in-the-loop tuning.** Task 6 needs your eyes on the running sandbox, and that works better in this session than from inside a subagent.
- **Where subagents do pay off:** the final independent review (fresh eyes on SOLID/DRY and leak traps). Optionally, if Task 4 fails in a confusing way, a debugging subagent.

Subagent-driven would be worth it only if you want a gated review after *every* task (most thorough, roughly 2× the cost). Given 7 tasks with strong TDD tests and existing client tests as a regression net, I don't think that's needed here.
