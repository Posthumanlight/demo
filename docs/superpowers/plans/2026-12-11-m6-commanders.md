# Milestone 6: Commanders Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. At execution start, copy this plan to `docs/superpowers/plans/2026-12-11-m6-commanders.md`.

**Goal:** Each side may field one off-grid **commander**. Commanders are built from shared actor systems (definitions, inheritance, stats, tags, passives, pools). They have their own stat catalog: attack, defence, magic, max Tactics Points and speed. They take turns in the initiative order and supply their side's **Tactics Points (TP)** pool.

**Architecture:** Shared parts move into base classes, with units and commanders as sibling subclasses:
- data: `ActorDef` → `UnitDef` / `CommanderDef`;
- compiled types: `ActorType` → `UnitType` / `CommanderType`, built by one `ActorTypeCompiler`;
- runtime: `BattleActor` → `BattleUnit` / `BattleCommander`.

"Unit" keeps meaning "a stack on the grid". `BattleState.actor(id)` resolves either kind, and the turn system works on actors only. Commanders use a second `StatCatalog` resolved through the same `StatRegistry`/`StatBlock` code.

**Tech Stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1.

**Execution:** I recommend **subagent-driven** execution: each task gets a fresh implementer and a reviewer. Tasks 3–6 build on each other's interfaces, so a wrong base class or a stray subclass reference (a script-leak trap) that slips through is expensive to fix later. **Native** execution (I implement everything, then one review at the end) is cheaper if you'd rather.

**Spec:** `docs/design/commanders-in-battle.md`, the renamed `heroes-in-battle.md`, rewritten in Task 0. The answers below are the spec's decisions.

## Context and decisions (Q&A, 2026-12-11)
- **Scope:** the core shared systems plus commander passives that modify **the commander's own stats**. Army-wide bonuses and active skills come later.
- **Commander stats:** a separate catalog `data/stats/commander_stat_catalog.tres`:
  - `attack`, `defence`, `magic`: no effect on their own; future abilities read them;
  - `max_tactics_points`: caps the side's TP;
  - `speed`: the turn order, exactly as for units.
- **Spelling:** "defence" with a c **everywhere**, including the existing unit stat (`defense` → `defence`).
- **Tactics Points (TP):** this is the "mana" of the old hero doc, renamed.
  - It is a **side-wide army resource**, pool id `tactics_points`, capped by the side commander's `max_tactics_points`.
  - It **starts full and doesn't regenerate yet**. A side without a commander has no TP.
  - Units keep their own per-stack `energy` pool unchanged.
- **Structure:** a shared actor base, with commander and unit as sibling classes (not a flagged `BattleUnit`).
- **A commander leaves the battle when its side has no living unit.** From then on it is skipped like a dead stack. A side with a commander but no units is out from the start. Commanders never count for victory.
- **Hero → commander:** the word changes everywhere in the docs and code (`TurnEntry.is_hero` → `is_commander`).

## Global Constraints
- Run every command from the repo root. `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`.
- Run `& $g --headless --path godot_files --import` after adding or renaming any `class_name` script.
- Full suite: `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`. Check the summary's test count and that there are **no** "leaked" / "ObjectDB instances were leaked" lines.
- **Leak traps:** never name a script's own `class_name` inside its instance methods. Use untyped `Array`s of sim objects in Node scripts. Keep script references acyclic: base classes never reference their subclasses.
- Static typing everywhere in `sim/`. Expected failures are returned as `SimResult`/`OrderResult`, never `push_error`.
- Determinism:
  - commander ids are assigned in a fixed order;
  - iterate `sorted_*` collections;
  - sort `StringName`s by `String(...)`.
- Renames move the `.gd.uid` sidecar too (`git mv` both files); no `.tres` references a moved script by `res://` path without being updated.
- **No commits.** The user commits on request. Each task ends with the full suite green instead.
- Docs first (Task 0). `CLAUDE.md` is updated in the final task.

## Review Focus
1. **A commander whose side is wiped out during the commander's own turn** (a `turn_started` trap kills its side's last unit): the turn ends at once, and the battle decides normally. Test in Task 6.
2. **A side with a commander but no units at scenario start:** the commander never appears in the order, and victory is unaffected. Test in Task 5 / Task 6.
3. **Stats in the wrong catalog:** a commander def with `hp`, or a unit def with `magic`, is a compile error naming the stat. An ability whose modifiers use commander stats fails on a unit. Test in Task 3.
4. **Commander ids in triggers:** a `turn_started` event of a commander resolves the commander as the source, never a unit or corpse with the same id. A rule owned by a commander stays active while its side is in the battle. Test in Task 6.
5. **Determinism with commanders:** replaying the same order log twice gives identical events and state, and commander ids are identical across runs. Test in Task 6.

---

### Task 0: Design docs (spec first)

**Files:**
- Rename `docs/design/heroes-in-battle.md` → `docs/design/commanders-in-battle.md` with `git mv`, and rewrite it.
- Modify (the words hero → commander and mana → Tactics Points (TP); defense → defence):
  - `docs/design/README.md`, `combat-overview.md`, `turn-order-and-actions.md`, `abilities.md`, `effects.md`, `tags.md`, `objectives-and-victory.md`, `conditions-and-events.md`;
  - `units-and-stats.md`, `attacks-and-damage.md` (defence only).

- [ ] **Step 1:** Rewrite `commanders-in-battle.md`. Status: *Implemented: role, stats, TP pool, own passives, turn order. Future: skills, army-wide bonuses, retreat, triggers.* It has these sections:
  - **§1 Role:**
    - off-grid, at most one per side;
    - it takes turns;
    - it can do nothing on its turn yet except end it;
    - it **leaves the battle when its side has no living unit** (resolves the old open question).
  - **§2 What a commander brings:** keep the table, with mana → TP.
  - **§3 Its turn:** the start steps run, then end turn.
  - **§4 Targeting:** keep as is.
  - **§5 Stats:**
    - the table of the separate commander catalog: `attack` / `defence` / `magic` (default 0, read only by abilities and passives), `max_tactics_points` (default 0), `speed` (default 0, 0..100, same meaning as the unit stat);
    - no `hp`; it can't die in battle;
    - tags from the shared tag catalog.
  - **§6 Tactics Points:**
    - a side-wide army resource, pool `tactics_points`;
    - max = the commander's `max_tactics_points`;
    - it starts full; there is no regen yet (it will come as a pool regen stat, refilled at the start of the commander's turn);
    - a side without a commander has none;
    - any of the side's abilities may spend it later.
  - **§7 Data:** `data/commanders/<id>.tres` (`CommanderDef`), with variants via `parent` (the same rules as units' §4.1, minus movement/size). Passive abilities modify the commander's own stats.
  - **§8 Open questions:** keep the remaining ones.
- [ ] **Step 2:** `turn-order-and-actions.md` §1.1: "A side's commander goes before its units of equal speed; a commander whose side has no living unit is skipped." Update §1.2 and the status line. `units-and-stats.md`: rename `defense` → `defence` in the §2.2 table and the text.
- [ ] **Step 3:** In `README.md`, rename the row to *commanders-in-battle.md: Implemented (core, stats, TP, own passives; skills, army bonuses: Future)*. Grep `docs/` for `(?i)hero|mana|defense`; the only expected hits are in historical text that has to stay.

### Task 1: Rename defense → defence everywhere

**Files** (from the exploration):
- `sim/stats/stat_ids.gd` (`DEFENSE` → `DEFENCE`);
- `sim/combat/damage_calculator.gd`: `DEFENSE_K` → `DEFENCE_K`, the trace step `&"defence"`, `ignores_defence`;
- `sim/combat/damage_breakdown.gd`: `effective_defence`, `after_defence`;
- `sim/combat/damage_request.gd`, `sim/core/trace_entry.gd` (comments);
- `client/battle/sandbox_hud.gd`: `SHOWN_STATS`, the trace step key, and the text `"Defence %d: %d -> %d"`;
- `data/stats/stat_catalog.tres`: sub-resource id `stat_defence`, `id = &"defence"`, `display_name = "Defence"`, and the `armor_penetration` description;
- `data/units/{gunship,titan,trooper,walker}.tres`;
- the tests listed by grep (`test_damage_calculator.gd`, `test_sandbox_attacks.gd` with `"Defence 2: 36 -> 35"`, etc.);
- `CLAUDE.md:124`.

- [ ] **Step 1:** Rename every match of `(?i)defen[cs]e` → `defence` / `Defence` / `DEFENCE` (identifiers, ids, text) in `godot_files/` and `CLAUDE.md`.
- [ ] **Step 2:** Run `--import`, then the full suite. The expected pass count equals the current 451, with no leaks.
- [ ] **Step 3:** Grep `godot_files CLAUDE.md docs` for `(?i)defense`. Expected: 0 matches.

### Task 2: Stat catalogs take their required ids; the commander catalog

**Files:**
- Modify:
  - `sim/data/stat_catalog.gd` (`validate`);
  - `sim/stats/stat_registry.gd` (`create`);
  - `sim/rules_data.gd`.
- Create:
  - `sim/stats/commander_stat_ids.gd`;
  - `data/stats/commander_stat_catalog.tres`.
- Test:
  - `tests/sim/stats/test_stat_registry.gd` (or the existing catalog test file);
  - `tests/sim/data/test_data_integrity.gd`.

**Interfaces (Produces):**
- `StatCatalog.validate(required_stats: Array[StringName], required_pools: Array[StringName] = []) -> PackedStringArray`.
- `StatRegistry.create(catalog: StatCatalog, required_stats: Array[StringName] = StatIds.REQUIRED, required_pools: Array[StringName] = []) -> SimResult`.
- `CommanderStatIds`:
  - `ATTACK = &"attack"`, `DEFENCE = &"defence"`, `MAGIC = &"magic"`, `MAX_TACTICS_POINTS = &"max_tactics_points"`, `SPEED = &"speed"`;
  - `TACTICS_POINTS = &"tactics_points"` (the pool);
  - `REQUIRED` = the five stats; `REQUIRED_POOLS = [TACTICS_POINTS]`.
- `RulesData`:
  - `const DEFAULT_COMMANDER_CATALOG := "res://data/stats/commander_stat_catalog.tres"`;
  - `var commander_stats: StatRegistry`;
  - `from_catalogs(stat_catalog, tag_catalog, commander_catalog: StatCatalog = null)`, where null loads the default.

- [ ] **Step 1: Failing tests:**
  - `test_catalog_checks_the_required_ids_it_is_given`: a catalog without `magic` fails `validate(CommanderStatIds.REQUIRED)` with `"required stat 'magic' is missing"`, and passes `validate([])`.
  - `test_missing_required_pool_is_reported`.
  - `test_commander_catalog_is_valid_and_has_the_commander_stats`: `RulesData.load_default().commander_stats` has all of `CommanderStatIds.REQUIRED`. `def_of(&"speed").max_value == 100`. The pool `tactics_points` has `max_stat == &"max_tactics_points"`, `start_full == true` and `regen_stat == &""`.
- [ ] **Step 2:** Run with `-gselect=` on these files. Expected: fail.
- [ ] **Step 3:** Implement. Data: `attack`, `defence`, `magic`, `max_tactics_points` (default 0, 0..1000000) and `speed` (0..100), with display names "Attack", "Defence", "Magic", "Tactics Points", "Speed". Pool `tactics_points`, `start_full = true`.
- [ ] **Step 4:** Run the full suite. Expected: green, no leaks.

### Task 3: Shared actor definitions, compiler and registry; CommanderDef

**Files:**
- Create:
  - `sim/data/actor_def.gd` (`ActorDef`);
  - `sim/data/commander_def.gd`;
  - `sim/data/commander_placement.gd`;
  - `sim/actors/actor_type.gd`;
  - `sim/actors/commander_type.gd`;
  - `sim/actors/actor_type_compiler.gd`;
  - `sim/actors/actor_type_registry.gd`.
- Modify:
  - `sim/data/unit_def.gd` (now `extends ActorDef`, keeping `movement_mode`, the consts and `create`);
  - `sim/units/unit_type.gd` (`extends ActorType`, keeping `movement_mode` and `size`);
  - `sim/units/unit_type_compiler.gd` (now a thin wrapper);
  - `sim/rules_data.gd`.
- Delete: `sim/units/unit_type_registry.gd`, replaced by `ActorTypeRegistry`.
- Test:
  - `tests/sim/actors/test_commander_type_compiler.gd` (new);
  - `tests/sim/units/test_unit_type_compiler.gd` (unchanged, must stay green);
  - `test_data_integrity.gd`.

**Interfaces (Produces):**
- `ActorDef extends Resource`: `id`, `display_name`, `parent: ActorDef`, `stats: Dictionary[StringName, int]`, `tags`, `tags_removed`, `abilities`, `abilities_removed`. These are moved out of `UnitDef` unchanged.
- `ActorType extends RefCounted`: `id`, `display_name`, `definition: ActorDef`, `base_stats`, `tags`, `effective_tags`, `abilities`, `has_tag()`. `CommanderType extends ActorType` adds nothing.
- `ActorTypeCompiler.compile(def: ActorDef, stats: StatRegistry, tags: TagRegistry, into: ActorType, kind: String, extra: Callable = Callable()) -> SimResult`:
  - owns the parent chain (cycle check, plus **every def in the chain has the same script as `def`**, else `"<kind> '<id>': parent '<pid>' is not a <kind>"`);
  - owns the stat/tag/ability merge (`_merge`), range checks, sorted tags and `effective_tags`;
  - `extra.call(chain: Array[ActorDef], type: ActorType) -> PackedStringArray` adds subclass fields and errors;
  - labels use `kind` (`"unit 'x': unknown stat 'magic'"`).
- `UnitTypeCompiler.compile(def, stats, tags) -> SimResult`: delegates, passing `UnitType.new()`, `"unit"` and a static `_unit_fields`, which sets `movement_mode` (last non-empty in the chain, else ground) and `size`.
- `ActorTypeRegistry._init(stats: StatRegistry, tags: TagRegistry, compile: Callable)` and `get_type(def: ActorDef) -> SimResult`, cached per def.
- `RulesData.unit_types` and `RulesData.commander_types` are both `ActorTypeRegistry`. Commanders compile with `ActorTypeCompiler.compile(def, commander_stats, tags, CommanderType.new(), "commander")`.
- `CommanderPlacement extends Resource`: `@export var side: int`, `@export var commander: CommanderDef`, plus `static create(side, commander)`.
- `CommanderDef.create(id, stats := {}, tags: Array[StringName] = [], parent: CommanderDef = null) -> CommanderDef`.

- [ ] **Step 1: Failing tests** (`test_commander_type_compiler.gd`):
  - `test_commander_compiles_against_the_commander_catalog`: `{magic: 3, max_tactics_points: 12, speed: 6}` compiles; `base_stats` at `magic` is 3; unlisted `attack` is 0.
  - `test_variant_inherits_and_overrides`: a child with `parent` and `{speed: 8}` keeps the parent's magic. `tags`/`tags_removed` behave as for units.
  - `test_unit_stat_on_a_commander_is_rejected`: `{hp: 5}` fails with `"commander 'c': unknown stat 'hp'"`.
  - `test_commander_stat_on_a_unit_is_rejected`: a `UnitDef` with `{magic: 1}` fails with `"unit 'u': unknown stat 'magic'"`.
  - `test_parent_of_another_kind_is_rejected`: a `CommanderDef` whose parent is a `UnitDef`.
  - `test_passive_with_commander_stats_validates_only_for_commanders`: an ability with a `max_tactics_points +5` modifier is OK on a commander and an error on a unit.
- [ ] **Step 2:** Run. Expected: fail (`CommanderDef` unknown).
- [ ] **Step 3:** Implement as specified, with `--import`. Existing `.tres` unit files load unchanged: `parent` is typed `ActorDef` now and the stored values are still `UnitDef`s.
- [ ] **Step 4:** `test_data_integrity.gd`:
  - compile every `data/commanders/*.tres` via `rules.commander_types`, with the file name equal to `id`;
  - abilities in `data/abilities/` must validate against **at least one** of `rules.stats` / `rules.commander_stats`;
  - add `data/commanders/field_commander.tres` (`{attack: 1, defence: 1, magic: 1, max_tactics_points: 10, speed: 6}`);
  - add `data/commanders/tactician.tres` (parent `field_commander`, `{magic: 3}`, ability `data/abilities/tactical_reserves.tres`: passive `max_tactics_points add 5`).
- [ ] **Step 5:** Run the full suite. Expected: green (all `test_unit_type_compiler` tests unchanged), no leaks.

### Task 4: Shared runtime actor; BattleCommander

**Files:**
- Create:
  - `sim/actors/battle_actor.gd`;
  - `sim/actors/actor_parts.gd`;
  - `sim/actors/battle_commander.gd`.
- Rename with `git mv`, then update the references:
  - `sim/tags/unit_tags.gd` → `actor_tags.gd` (`ActorTags`);
  - `sim/stats/unit_pools.gd` → `actor_pools.gd` (`ActorPools`).
- Modify:
  - `sim/battle/battle_unit.gd` (`extends BattleActor`);
  - `sim/abilities/passive_abilities.gd` (the `ActorTags` type);
  - `sim/stats/stat_block.gd` (comment).
- Test: `tests/sim/actors/test_battle_commander.gd` (new).

**Interfaces (Produces):**
- `BattleActor extends RefCounted`:
  - fields `id: int`, `side: int`, `stats: StatBlock`, `pools: ActorPools`, `tags: ActorTags`;
  - `has_tag(tag)`;
  - virtual `speed() -> int` (push_error if not overridden);
  - virtual `actor_type() -> ActorType`;
  - `display_name() -> String` (= `actor_type().display_name`);
  - virtual `is_commander() -> bool` (default false).
  - **It never references its subclasses.**
- `ActorParts` (RefCounted: `stats`, `tags`, `pools`): `static build(type: ActorType, stat_registry: StatRegistry, tag_registry: TagRegistry) -> ActorParts`. It builds the StatBlock and ActorTags, runs `PassiveAbilities.install`, **then** the pools, so the starting pools include passive modifiers. Both `create`s use it (DRY).
- `BattleUnit`:
  - keeps `type: UnitType`, `anchor`, `health` and every existing method;
  - `speed()` returns `stats.value(StatIds.SPEED)`;
  - `create` uses `ActorParts`; its signature is unchanged.
- `BattleCommander extends BattleActor`:
  - `type: CommanderType`;
  - `speed()` returns `stats.value(CommanderStatIds.SPEED)`;
  - `is_commander()` returns true;
  - `tactics_points() -> ResourcePool` returns `pools.pool(CommanderStatIds.TACTICS_POINTS)`;
  - `static create(id: int, type: CommanderType, side: int, stat_registry: StatRegistry, tag_registry: TagRegistry) -> BattleCommander`.

- [ ] **Step 1: Failing tests:**
  - `test_commander_starts_with_full_tactics_points`: max 10, so current is 10.
  - `test_own_passives_apply_before_pools`: the tactician has `max_tactics_points` 15 and TP 15. `stats.modifiers_of(&"max_tactics_points")[0].source == &"ability:tactical_reserves"`.
  - `test_speed_and_tags`: `speed()` equals the speed stat; `has_tag` sees type tags and granted tags.
  - `test_unit_speed_is_its_speed_stat`: a BattleUnit's `speed()`.
- [ ] **Step 2:** Run. Expected: fail.
- [ ] **Step 3:** Implement, then `--import`.
- [ ] **Step 4:** Run the full suite. Expected: green, no leaks (the base must not reference its subclasses).

### Task 5: Scenario, factory and battle state know commanders

**Files:**
- Modify:
  - `sim/data/battle_scenario_def.gd`: add `@export var commanders: Array[CommanderPlacement] = []`, and an optional parameter on `create`;
  - `sim/battle/battle_factory.gd`;
  - `sim/battle/battle_state.gd`;
  - `tests/helpers/battle_builder.gd`.
- Test: `tests/sim/battle/test_battle_factory.gd`, `tests/sim/battle/test_battle_state.gd`.

**Interfaces (Produces):**
- `BattleState`:
  - `add_commander(c: BattleCommander)`;
  - `commander(id) -> BattleCommander` (raw);
  - `commander_of(side) -> BattleCommander` (raw, or null);
  - `side_in_battle(side) -> bool`: the side has a living unit, backed by a per-side living count kept in `add_unit` / `kill_unit`;
  - `actor(id) -> BattleActor`: the living unit, or the commander if `side_in_battle(its side)`, else null;
  - `sorted_actors() -> Array[BattleActor]`: the actors that `actor()` would return, by id;
  - `side_pool(side, pool_id) -> ResourcePool`: the commander's pool, or null.
  - `unit()`, `sorted_units()` and occupancy are unchanged: they never contain commanders.
- `BattleFactory`:
  - unit ids are `1..N` as now;
  - commanders get `N+1…` in **ascending side order**;
  - errors: `"commander placement %d has no commander"`, `"side %d has more than one commander"`, plus the compile errors;
  - commander sides are added to the collected sides.
- `BattleBuilder.commander(side: int, stats: Dictionary = {}, abilities: Array[AbilityDef] = [], tags: Array[StringName] = []) -> BattleBuilder`, with an inline `CommanderDef` `"c<side>"`.

- [ ] **Step 1: Failing tests:**
  - `test_commanders_get_ids_after_units_in_side_order`: two units and commanders for sides 2 and 1 give side 1 → id 3 and side 2 → id 4.
  - `test_two_commanders_on_one_side_are_rejected`.
  - `test_commander_is_not_a_unit`: `state.unit(cid) == null`, `occupancy` is empty at every cell, `sorted_units()` excludes it, and `actor(cid)` returns it.
  - `test_commander_leaves_when_its_side_is_wiped`: kill the side's only unit via `DamageService.deal`, then `actor(cid) == null` and `side_in_battle(side) == false`.
  - `test_side_without_units_has_its_commander_out_from_the_start` (Review Focus 2).
  - `test_side_pool_is_the_commanders_tactics_points`: `side_pool(1, &"tactics_points").current == 10`; a side without a commander gives null.
- [ ] **Step 2:** Run. Expected: fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite. Expected: green.

### Task 6: The turn system works on actors

**Files:**
- Modify:
  - `sim/turns/turn_entry.gd` (`is_hero` → `is_commander`);
  - `sim/turns/turn_order.gd`: `entries_for` builds from `state.sorted_actors()`, `actor.speed()` and `actor.is_commander()`;
  - `sim/turns/turn_start_step.gd` and `energy_regen_step.gd`: `run(state, actor: BattleActor)`;
  - `sim/turns/turn_sequencer.gd`: the three `state.unit(...)` lookups become `state.actor(...)`, at lines 38, 75 and 87–96;
  - `sim/orders/end_turn_order.gd`: the field becomes `actor: int`, with payload key `"actor"`;
  - `sim/orders/end_turn_order_handler.gd`: validates with `state.actor`, with the message `"no actor %d"`;
  - `sim/battle/battle_engine.gd`: the message `"actor %d is not the active actor (%d)"`;
  - `sim/triggers/trigger_contexts.gd`: `state.actor(id)` first, then `corpse`;
  - `sim/triggers/trigger_registry.gd`: the owner is alive when `state.actor(owner_id) != null`;
  - `sim/turns/turn_state.gd` (wording).
- Test:
  - `test_turn_order.gd`, `test_turn_sequencer.gd`, `test_battle_engine.gd`;
  - `test_codecs.gd` (the `"actor"` key);
  - `test_trigger_dispatcher.gd`;
  - `test_turn_determinism.gd`.

- [ ] **Step 1: Failing tests:**
  - `test_commander_goes_first_among_its_sides_equal_speed`: entries from a state with a speed-5 unit and a speed-5 commander of side 1 put the commander first.
  - `test_commander_takes_a_turn_and_ends_it`:
    - the commander is active;
    - `after_action` returns `[]` (its turn does not end by itself);
    - `engine.submit(EndTurnOrder.new(cid))` is OK and passes the turn;
    - `MoveOrder` / `AttackOrder` with `cid` fail with `UNKNOWN_UNIT`.
  - `test_commander_of_a_wiped_side_is_skipped`: after its side's last unit dies, the next round's `RoundStartedEvent.order` excludes `cid`.
  - `test_wiping_the_side_during_the_commanders_turn_ends_it` (Review Focus 1): a `turn_started` trap (`TriggerFixtures.install`) kills the commander's last unit on the commander's turn. Then `turn_ended(cid)` follows and `battle_ended` follows.
  - `test_commander_turn_events_resolve_the_commander` (Review Focus 4): a commander-owned `turn_started` listener with condition `self == source` fires on the commander's turn.
  - `test_end_turn_order_round_trip`: the codec uses `"actor"`.
  - Determinism (Review Focus 5): the existing replay-twice test gains `.commander(1, {speed: 7})` and `.commander(2, {speed: 3})`, plus an `EndTurnOrder` for each commander turn. **Use a new test function**, so the existing golden values stay untouched.
- [ ] **Step 2:** Run. Expected: fail.
- [ ] **Step 3:** Implement. `NOT_ACTIVE_UNIT` keeps its code value, so there is no wire change. Leave `BattleOrder.VERSION` at 1, since nothing is persisted yet.
- [ ] **Step 4:** Run the full suite. Expected: green, no leaks.

### Task 7: Sandbox client shows commander turns

**Files:**
- Modify:
  - `client/battle/sandbox_controller.gd` (`_sync_to_turn`, `_refresh_highlights`, `end_turn`);
  - `client/battle/sandbox_hud.gd` (`show_turns`, a new `show_commander`, the turn status);
  - `client/battle/battle_sandbox.gd` (wiring only, if needed).
- Test: `tests/client/test_battle_sandbox.gd` or `test_sandbox_attacks.gd` (a new scenario with commanders).

**Interfaces:**
- `SandboxHud.describe_actor(actor) -> String`, static: a unit gives `"Trooper x10  #3"` (as now); a commander gives `"[Cmd] Field Commander  #7"`.
- `SandboxHud.show_commander(c: BattleCommander)`, with lines:
  - `"<name>  #<id>  (side <s>)"`;
  - one stat line for each `CommanderStatIds.REQUIRED` stat, reusing `_stat_line`;
  - `"Tactics Points: <cur>/<max>"`;
  - tags and abilities, as for units.
- On a commander's turn the turn status reads `"Commander's turn: TP <cur>/<max>"`, not Move/Action.
- On a commander's turn the controller:
  - selects nothing and draws no active highlight;
  - still emits `turn_changed`;
  - shows the commander's info;
  - lets taps on units inspect them only (`_is_commanding()` is false);
  - makes End turn submit `EndTurnOrder.new(active_id)`.

- [ ] **Step 1: Failing tests:**
  - `test_commander_turn_shows_in_the_order_bar_and_ends_with_the_button`: the scenario's commander has the highest speed. The order bar's first line contains `"[Cmd]"`, `_turn_status.text` begins with `"Commander's turn: TP 10/10"`, and `controller.end_turn()` makes a unit active, which is then selected.
  - `test_describe_actor_wording`.
- [ ] **Step 2:** Run. Expected: fail.
- [ ] **Step 3:** Implement. Untyped `Array` for sim objects in Node scripts.
- [ ] **Step 4:** Run the full suite plus a headless boot check: `& $g --headless --verbose --path godot_files --quit-after 120` exits 0, with no errors or leaks.

### Task 8: Demo content, CLAUDE.md and final verification

**Files:**
- Modify:
  - `tools/generate_demo_content.gd` (a `COMMANDERS` constant: `[[&"field_commander", 1], [&"tactician", 2]]`);
  - the regenerated `data/scenarios/demo_sandbox.tres`;
  - `tests/.../test_demo_content.gd` (the demo has 2 commanders);
  - `CLAUDE.md`.

- [ ] **Step 1:** Extend `test_demo_content.gd` (failing): the demo scenario builds with one commander per side, and `side_pool(2, &"tactics_points").current == 15`.
- [ ] **Step 2:** Update the generator, then run `& $g --headless --path godot_files -s res://tools/generate_demo_content.gd`. The test passes.
- [ ] **Step 3:** CLAUDE.md:
  - a new **Actors** bullet: the `ActorDef` / `ActorType` / `BattleActor` siblings, `ActorTypeCompiler` as the one place for inheritance, `ActorParts`, `state.actor()` vs `state.unit()`, commanders leaving with their side, and the commander catalog with `CommanderStatIds`;
  - a stats note: resolve ids through the holder's own registry (`actor.stats.registry()`), because units and commanders use different catalogs;
  - Tactics Points (`state.side_pool`);
  - remove "Status: … Built so far" staleness;
  - defence spelling.
- [ ] **Step 4:** Final verification:
  - `--import`, then the full suite: all green, the count reported, 0 leak lines;
  - the verbose boot check is clean;
  - grep `(?i)\bhero` and `(?i)defense` over `godot_files/ docs/ CLAUDE.md` shows no stale uses.
  - Manual: run the sandbox. The order bar shows `[Cmd]` lines; on a commander's turn, End turn passes it on.

## Raised issues (not in M6)
- `StatChangeService` is typed to `BattleUnit`, and `new_modifier` resolves ids through `state.rules.stats`. Changing a commander's stats **in battle** needs both generalised to `BattleActor` and the holder's registry. Nothing does that in M6 (passives are construction).
- Events still say `unit_*` (`unit_pool_changed`, `unit_stats_changed`). Rename them to `actor_*` when commander stats or TP first change in battle (TP spending comes with skills).
- Army-wide commander bonuses (auras by tag), active skills, TP regen and retreat are later milestones. The data hooks are ready: the pool's `regen_stat`, `AbilityDef.Kind`.
- Future summons need a battle-wide actor id allocator, since commanders take ids after the placed units.
