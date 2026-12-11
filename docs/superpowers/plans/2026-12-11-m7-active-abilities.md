# Milestone 7: Active Abilities Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. At execution start, copy this plan to `docs/superpowers/plans/2026-12-11-m7-active-abilities.md`.

**Goal:** A shared, data-driven active-ability system with these abilities on top of it:
- four commander skills: Rally (give a unit another turn), Strike (one target), Bombard (2×2 area), Resurrect;
- one gunship skill: Line Shot, a piercing straight-line shot.

**Architecture:** abilities.md's building blocks, made real as `Resource` classes. Like `Condition`, each class is both data and its evaluator.
- An active `AbilityDef` holds:
  - one **targeting** block (unit or cell, a filter, and an **area shape**);
  - **cost** blocks (a pool cost for unit energy or side TP, a cooldown);
  - turn flags (`consumes_action`, `ends_turn`);
  - **operation** blocks (deal damage, resurrect, grant an extra turn).
- One `UseAbilityOrder` and one handler resolve every ability through a stateless `AbilityService`. The client preview uses the same service.
- How many abilities an actor can use per turn comes from a new **`actions_per_turn`** stat in both catalogs. A passive or an item can raise it.

**Tech Stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1.

**Execution:** Subagent-driven, as in M6. Tasks 2–8 build on each other's interfaces.

**Spec:** these design docs, updated in Task 0, plus the decisions below:
- `docs/design/abilities.md`
- `docs/design/commanders-in-battle.md`
- `docs/design/turn-order-and-actions.md`
- `docs/design/units-and-stats.md`
- `docs/design/attacks-and-damage.md`
- `docs/design/conditions-and-events.md`

## Context and decisions (Q&A, 2026-12-11)
- **Structure:** data building blocks (abilities.md), not one script per ability. New abilities are new `.tres` data. A new *kind* of block is one new class that every ability can use.
- **Action model:** every actor has an `actions_per_turn` stat (default 1) in both the unit and the commander catalogs.
  - Each active ability declares `consumes_action` (uses 1 action) and `ends_turn`. Free abilities use no action.
  - The basic attack is unchanged: it uses 1 action and ends the turn.
  - This replaces the "commanders have no action economy" proposal in commanders-in-battle.md §3.
- **Rally:**
  - The chosen **friendly** unit gets a **full extra turn right after the commander's turn**; then the round continues. Its normal turn later in the round is unaffected.
  - Any friendly living unit can be chosen.
  - Several extra turns granted in one turn run in the order they were granted.
- **Commander damage** = base + commander `magic` × factor, as data. The target's defence still reduces it through the normal pipeline.
- **Resurrect:**
  - A damaged friendly stack gets HP that revives dead creatures, up to its `starting_count`.
  - A **destroyed** friendly stack comes back from its corpse. It returns to its old cells if they are free, **otherwise to the nearest free cells**.
  - A revived stack acts from the next round.
- **Line Shot (gunship):**
  - The shot goes from the gunship in the aimed direction, with a fixed length, **1 tile wide**.
  - It **pierces**, hits **hostile stacks only**, and is **stopped by line-of-sight-blocking terrain**.
  - Costs: **unit energy + cooldown + the action**.
- **Bombard:** a 2×2 square. The tapped cell is its top-left corner. It hits **hostile only**.
- **TP:** still **no regeneration** in M7.
- **Commander skills:** they ignore range and line of sight (commanders-in-battle.md §4, now confirmed).

### My calls (stated so they can be corrected)
- **Demo numbers:**

  | Ability | Owner | Targeting | Costs | Turn flags | Operation |
  |---|---|---|---|---|---|
  | `rally` | commanders | friendly unit | TP 8 | action | grant extra turn |
  | `strike` | commanders | hostile unit | TP 5 | **free** | damage 15 + 3 × magic |
  | `bombard` | commanders | cell, square 2, hostile | TP 8 | action | damage 10 + 2 × magic to each |
  | `resurrect` | commanders | own-side unit or corpse | TP 10 | action + **ends turn** | resurrect 20 + 10 × magic HP |
  | `line_shot` | gunship | cell, line 6 × 1, hostile | energy 15, cooldown 2 | action + ends turn | damage = 75 % of basic attack (attack × count) |

  `field_commander` lists the four skills, and `tactician` inherits them.
- **An extra turn is a normal turn:** start-of-turn steps run, so energy regenerates and cooldowns count down.
- **Resurrect targets the caster's own side only** (not allies). That way a wiped-out allied side can't come back with its commander.
- **Placement when a corpse's cells are taken:** the free anchor nearest the corpse's anchor. Nearest means the smallest `GridMath.distance` offset, with ties broken by y, then x. The footprint must be in bounds, passable and free, searching up to distance 3. If there is no spot, the ability can't target that corpse.
- **Line geometry:**
  - The origin is the user's footprint cell nearest the aimed cell (ties by y, then x).
  - The line is a `GridLine.trace` from the origin through the aimed cell, extended until it has `length` cells outside the footprint. The aimed cell may be anywhere except inside the footprint.
  - The line stops before the first cell whose terrain blocks line of sight, using the same per-cell rule as `LineOfSight`.
- **Affected units** are ordered by distance from the area's origin, then by unit id (abilities.md §3.1 step 4).
- **Charges, per-turn and per-round limits, `ability_used(before)` reactions and AI use** are not in scope. The cost interface leaves room for them.

## Global Constraints
- Run commands from the repo root. `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`.
- Run `& $g --headless --path godot_files --import` after adding or renaming any `class_name` script.
- Full suite: `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`. Report the test count. There must be **no** "leaked" lines, and the `--headless --verbose --quit-after 120` boot must be clean.
- **Leak traps:**
  - never name a script's own `class_name` inside its instance methods;
  - in Node scripts, use untyped `Array`s for sim objects;
  - keep references acyclic: block base classes never reference their subclasses;
  - blocks reference `BattleState` only as a parameter type, the same way `Condition` does.
- **No abstract intermediate `class_name` under `BattleEvent` or `BattleOrder`.** `test_codecs.gd` requires every direct subclass to have a `TYPE` and be registered. Every new order and event is registered in its codec.
- **Determinism:**
  - ids are `int`, and iteration goes through `sorted_*`;
  - shapes are integer math with a fixed cell order;
  - all randomness (crits) comes from `state.random`.
- **Expected failures are returned as `OrderResult` codes.** Append new codes at the end of the enum.
- **Remove HP only through `DamageService.deal`.**
- **Validation is atomic:** a rejected ability changes nothing, including pools, cooldowns, RNG and the turn.
- **No commits** (the user commits). Use `git mv` / `git rm` for moves and deletions only. Leave `docs/factions/` alone.
- Docs first (Task 0). CLAUDE.md is updated in the last task.

## Review Focus
1. **A rejected ability changes nothing.** This covers not enough TP or energy, on cooldown, no action left, an invalid target, and a corpse with no free spot. Pools, cooldowns, the RNG draw count and `turns` are unchanged. Test in Task 6.
2. **The battle can end on a free ability.** Strike kills the last hostile on the commander's turn: `battle_ended` follows in the same submit, and nothing runs after it. Test in Task 6.
3. **An extra turn goes to a unit that dies first.** A `turn_started` trap or a damage source kills it before the turn comes up, so the turn is skipped. Two Rallies in one turn run in the order granted. Test in Task 7.
4. **Line Shot geometry:**
  - a 2×2 origin;
  - aiming diagonally;
  - aiming at a cell inside its own footprint is rejected;
  - stopping at a high wall;
  - friendlies in the line are untouched.

  Test in Task 3.
5. **Determinism:** replaying an order log that contains every ability twice gives identical events and state. Test in Task 9.

---

### Task 0: Design docs (spec first)
**Files:** `docs/design/abilities.md`, `commanders-in-battle.md`, `turn-order-and-actions.md`, `units-and-stats.md`, `attacks-and-damage.md`, `conditions-and-events.md`, `README.md`.
- [ ] **Step 1: abilities.md.**
  - Status: active abilities are implemented, with targeting (unit/cell, filters, shapes `single` / `square` / `line`), costs (pool cost own/side, cooldown), turn flags and operations (`deal_damage`, `resurrect`, `grant_extra_turn`). Charges, per-turn limits, reactions, triggers and auras stay *Future*.
  - §3: `consumes_action` uses one of the actor's `actions_per_turn`.
  - §4: implemented components.
  - §5.1: add `square N` (the target cell is the top-left corner) and the exact `line` geometry above.
  - §6: add `grant_extra_turn`. Write down the implemented amount formula: flat + Σ stat(role) × percent; and "attack-scaled" = the basic-attack pipeline at a percent.
  - §8.1-style example table of the five shipped abilities.
- [ ] **Step 2: commanders-in-battle.md.**
  - §1: commanders use skills.
  - §2: battle skills are implemented.
  - §3: the commander's turn uses `actions_per_turn`; free skills don't use an action. Remove the "no action economy" proposal.
  - §4: ignoring range and LOS is confirmed.
  - §5: the `actions_per_turn` stat.
  - §6: TP is spent by skills; still no regeneration.
  - Resolve the §8 open question about per-turn limits with `actions_per_turn`.
- [ ] **Step 3: turn-order-and-actions.md.**
  - §1.2: an **extra turn** (granted by an ability) is inserted right after the current turn, in the order granted. A unit **resurrected** from a corpse first acts next round.
  - §3: "one action" becomes `actions_per_turn` actions (default 1).
  - §3.1: abilities declare their flags.
- [ ] **Step 4: units-and-stats.md.**
  - Add `actions_per_turn` (default 1, 0..10) to the §2.3 table.
  - §1: resurrect raises `count` up to `starting_count`, and a destroyed stack can return from its corpse.
- [ ] **Step 5: attacks-and-damage.md.**
  - Damage can come from an ability with a flat amount (no stack scaling, no crit unless the source has `crit_chance`).
  - A commander can be the damage source.
  - Area damage is implemented.
- [ ] **Step 6: conditions-and-events.md and README.md.**
  - conditions-and-events.md: list the new events `ability_used`, `extra_turn_granted` and `unit_revived`.
  - README.md: update the statuses.

### Task 1: `actions_per_turn`, the action budget
**Files:**
- Modify:
  - `data/stats/stat_catalog.tres` and `data/stats/commander_stat_catalog.tres`: stat `actions_per_turn`, default 1, 0..10, "Actions per turn";
  - `sim/stats/stat_ids.gd` and `sim/stats/commander_stat_ids.gd`: add `ACTIONS_PER_TURN` to both `REQUIRED` lists;
  - `sim/actors/battle_actor.gd` (virtual `actions_per_turn() -> int`), `battle_unit.gd`, `battle_commander.gd`;
  - `sim/turns/turn_state.gd`, `sim/turns/turn_sequencer.gd` (`_start_turn`).
- Test: `tests/sim/turns/test_turn_state.gd` (or the existing turn tests), `test_battle_engine.gd`.

**Produces:**
- `TurnState`:
  - `actions_used: int` and `actions_allowed: int` replace the bool `action_used`;
  - `begin_turn(index, actions_allowed := 1)`;
  - `can_act()` is `actions_used < actions_allowed`;
  - `pay(cost)` increments `actions_used` when `uses_action`.
- `ACTION_USED` keeps its code value.
- The sequencer reads `actor.actions_per_turn()` when the turn starts.

- [ ] **Step 1: Failing tests:**
  - `test_two_actions_allow_two_action_orders`: a unit with `actions_per_turn: 2` makes a move-less attack. `can_act()` is still true (no `ends_turn`), checked with a TurnCost built on `uses_action` alone.
  - `test_default_is_one_action`: after paying one action, `check_affordable` gives `ACTION_USED`.
  - `test_commander_actions_per_turn_from_its_catalog`: a commander with `{actions_per_turn: 3}` has `turns.actions_allowed == 3` on its turn.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement, update the HUD `turn_status` wording to "Actions: n/m", and run `--import`.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 2: Ability data model and validation
**Files:**
- Create, under `sim/abilities/`:
  - `ability_targeting.gd` (abstract `AbilityTargeting`), `unit_targeting.gd`, `cell_targeting.gd`;
  - `target_filter.gd` (`TargetFilter`);
  - `area_shape.gd` (abstract), `single_shape.gd`, `square_shape.gd`, `line_shape.gd`;
  - `ability_cost.gd` (abstract), `pool_cost.gd`, `cooldown_cost.gd`;
  - `ability_operation.gd` (abstract), `deal_damage_operation.gd`, `resurrect_operation.gd`, `grant_extra_turn_operation.gd`;
  - `amount_formula.gd` (`AmountFormula`), `amount_term.gd`, `damage_amount.gd` (abstract), `formula_damage.gd`, `attack_damage.gd`.
- Modify: `sim/data/ability_def.gd`.
- Test: `tests/sim/abilities/test_ability_def.gd`.

**Produces (data fields; evaluation comes in later tasks):**
- `AbilityDef`:
  - adds `targeting: AbilityTargeting`, `costs: Array[AbilityCost]`, `consumes_action: bool`, `ends_turn: bool`, `operations: Array[AbilityOperation]`, and `is_active() -> bool`;
  - `validate(stats, tags)` accepts PASSIVE and ACTIVE, and still rejects the other kinds;
  - an ACTIVE ability needs a targeting block and at least one operation, and delegates to each block's `validate(stats, tags) -> PackedStringArray`.
- `TargetFilter`: `relation: Relation { HOSTILE, FRIENDLY, OWN_SIDE, ANY }`, `query: TagQuery` (optional).
- `UnitTargeting`: `filter`, `range: int = -1` (−1 means unlimited), `requires_line_of_sight: bool`, `allow_corpses: bool`.
- `CellTargeting`: `range: int = -1`, `shape: AreaShape`, `area_filter: TargetFilter`.
- Shapes:
  - `SquareShape`: `size: int` (≥ 1).
  - `LineShape`: `length: int` (≥ 1), `width: int = 1`. Only width 1 is supported; anything else is a validation error.
- Costs:
  - `PoolCost`: `pool: StringName`, `amount: int` (≥ 1), `scope: Scope { OWN, SIDE }`.
  - `CooldownCost`: `turns: int` (≥ 1).
- Amounts:
  - `AmountTerm`: `role: StringName` (`&"self"`), `stat: StringName`, `percent: int`.
  - `AmountFormula`: `flat: int`, `terms: Array[AmountTerm]`.
  - `FormulaDamage`: `formula`. `AttackDamage`: `stat := &"attack"`, `percent := 100`.
- Operations:
  - `DealDamageOperation`: `amount: DamageAmount`, `ignores_defence: bool`.
  - `ResurrectOperation`: `amount: AmountFormula`.
  - `GrantExtraTurnOperation`: no fields.
- **Validation is per holder catalog.** A term or a pool must exist in the catalog the ability is compiled against: the `PoolCost` pool id is checked against the registry's pools, and term stats against its stats. A `SIDE` pool is checked against the commander registry. Pass `RulesData` through only if the signature allows it without a cycle; otherwise validate `SIDE` pools in `test_data_integrity`.

- [ ] **Step 1: Failing tests:**
  - an active ability with targeting and an operation validates;
  - one without targeting gives `"ability 'x': active ability needs targeting"`;
  - an unknown term stat on a unit (`magic`) is rejected when the unit compiles;
  - a `LineShape` with width 2 is rejected;
  - `kind = TRIGGER` is still rejected.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement the classes as exported data with `validate`. Each abstract method calls `push_error` if it isn't overridden.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 3: Targeting, areas and geometry (pure)
**Files:**
- Modify: the Task 2 targeting, filter and shape classes.
- Create: `sim/abilities/ability_target.gd` (`AbilityTarget`).
- Possibly modify: `sim/combat/line_of_sight.gd`, to expose a per-cell blocking predicate. Reuse it; don't duplicate it.
- Test: `tests/sim/abilities/test_ability_targeting.gd`, `test_area_shapes.gd`.

**Produces:**
- `AbilityTarget` (a RefCounted value):
  - `static unit(id)` / `static cell(c)`, `is_unit()`, `unit_id`, `cell`;
  - `to_dict()` gives `{"unit": id}` or `{"cell": [x, y]}`; `static from_dict(d)`.
- `AbilityTargeting.check(state, user: BattleActor, target: AbilityTarget) -> OrderResult`. Codes: `UNKNOWN_TARGET`, `OUT_OF_RANGE`, `NO_LINE_OF_SIGHT`, the new `INVALID_TARGET`, and the new `NO_FREE_SPACE` for a corpse that can't be placed.
- `AbilityTargeting.affected(state, user, target) -> Array` of affected `BattleUnit`s, or the corpse for Resurrect, ordered by distance from the origin, then id.
- `AbilityTargeting.area_cells(state, user, target) -> Array[Vector2i]` for previews.
- `AreaShape.cells(state, user: BattleActor, target_cell: Vector2i) -> Array[Vector2i]`, in a fixed order.
- `TargetFilter.accepts(state, user, unit) -> bool`, built on `state.relations` and `TagQuery.matches`.
- Range for a unit user is `Footprint.distance`. A commander (no anchor) ignores range and LOS.

- [ ] **Step 1: Failing tests (exact geometry):**
  - Square 2 at (3, 1) gives (3,1), (4,1), (3,2), (4,2). Cells out of bounds are dropped.
  - Bombard hits only hostile stacks with any footprint cell in the square. A 2×2 hostile overlapping by one cell is hit.
  - Line 6 from a 1×1 user at (0, 2) aimed at (2, 2): cells (1,2)…(6,2).
  - A 2×2 user at (0, 0) aimed at (5, 5): the diagonal starts from footprint cell (1, 1).
  - A line aimed inside the user's own footprint gives `INVALID_TARGET`.
  - A high wall at (3, 2) stops the line at (2, 2).
  - A friendly stack in the line is not affected.
  - Strike on a friendly gives `INVALID_TARGET`.
  - A commander user ignores range and LOS.
  - A unit user with `range 3` gets `OUT_OF_RANGE`.
  - `AbilityTarget` survives a JSON round trip.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 4: Damage from any actor, flat or attack-scaled
**Files:**
- Modify:
  - `sim/combat/damage_request.gd`: `source: BattleActor`, nullable; add `flat_amount: int = -1`;
  - `sim/combat/damage_calculator.gd`;
  - `sim/combat/damage_service.gd` if it touches the source type.
- Test: `test_damage_calculator.gd`, `test_damage_service.gd`.

**Produces:**
- When `flat_amount >= 0`:
  - the base is `flat_amount`, with no stack scaling;
  - the percent step still applies;
  - crit chance and armour penetration are read only if the source's stat registry `has()` the stat, otherwise 0;
  - defence, minimum-1, hooks, `damage_taken` and the trace run as before.
- `DamageRequest.from_formula(source: BattleActor, target, amount: int, ability) -> DamageRequest`.
- The basic-attack path is unchanged, and so are its golden values.

- [ ] **Step 1: Failing tests:**
  - `test_flat_amount_skips_stack_scaling_but_not_defence`: flat 20 against defence 2 gives `floor(20*100/102) = 19`.
  - `test_commander_source_deals_damage_without_crit`: a commander source, flat 10, 0 RNG draws; the event's source id is the commander id.
  - `test_basic_attack_unchanged`: the existing determinism suites are green.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 5: Costs and per-actor ability state
**Files:**
- Create:
  - `sim/abilities/actor_ability_state.gd` (`ActorAbilityState`: cooldowns by ability id);
  - `sim/turns/ability_cooldown_step.gd`.
- Modify:
  - `sim/actors/actor_parts.gd` / `battle_actor.gd` (field `abilities_state: ActorAbilityState`);
  - `pool_cost.gd`, `cooldown_cost.gd`;
  - `sim/battle/battle_services.gd` (register the step).
- Test: `tests/sim/abilities/test_ability_costs.gd`.

**Produces:**
- `AbilityCost.check(state, user, ability: AbilityDef) -> OrderResult`. Codes: the new `NOT_ENOUGH_RESOURCE` and `ON_COOLDOWN`.
- `AbilityCost.pay(state, user, ability) -> Array[BattleEvent]`. A pool cost emits `UnitPoolChangedEvent(holder_id, pool, current)`, where `holder_id` is the commander for a `SIDE` cost.
- `ActorAbilityState`: `cooldown(id) -> int`, `start_cooldown(id, turns)`, `tick() -> void`.
- `AbilityCooldownStep` (a `TurnStartStep`) ticks the actor's cooldowns at the start of its turn. It is registered before `EnergyRegenStep`.
- **Cooldown semantics:** `cooldown 2` means the ability is unusable on the next 2 of the owner's turns. It is set to `turns + 1` when paid, and is usable when it reaches 0 after the ticks.

- [ ] **Step 1: Failing tests:**
  - a `SIDE` cost spends TP from `state.side_pool`;
  - an `OWN` cost spends the unit's `energy`;
  - insufficient funds give `NOT_ENOUGH_RESOURCE` and change nothing;
  - cooldown 2 blocks the next 2 owner turns and allows the third;
  - a side without a commander can't pay a `SIDE` cost.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 6: The order, the handler, the service, and Deal Damage
**Files:**
- Create:
  - `sim/orders/use_ability_order.gd` (`UseAbilityOrder`, TYPE `&"use_ability"`, fields `actor`, `ability_id`, `target: AbilityTarget`);
  - `sim/orders/use_ability_handler.gd`;
  - `sim/abilities/ability_service.gd` (`AbilityService`);
  - `sim/abilities/ability_context.gd`;
  - `sim/events/ability_used_event.gd` (`AbilityUsedEvent`, TYPE `&"ability_used"`: `actor_id`, `ability_id`, `target`, `affected_ids`, `area_cells`).
- Modify:
  - `deal_damage_operation.gd`;
  - `battle_order_codec.gd`, `battle_event_codec.gd`;
  - `battle_services.gd`: `abilities: AbilityService`; register the handler; add `abilities` to `TriggerServices` so operations can later run as trigger actions.
- Test: `tests/sim/abilities/test_use_ability.gd`, `test_codecs.gd` (automatic), `test_serialization.gd`.

**Produces:**
- `AbilityService`:
  - `find(user, ability_id) -> AbilityDef`: the user's own compiled list, ACTIVE only;
  - `validate(state, order) -> OrderResult`: the ability exists, then each cost's `check`, then `targeting.check`;
  - `turn_cost(ability) -> TurnCost(false, consumes_action, ends_turn)`;
  - `resolve(state, order) -> Array[BattleEvent]`: pay the costs, emit `AbilityUsedEvent`, then run each operation over `affected` in order;
  - `preview(state, order) -> AbilityPreview`: area cells, affected ids, and a `DamagePreview` per affected unit for damage operations.
- `AbilityContext`: state, user, ability, target, services. It gives operations what they need without each one taking a long parameter list.
- `AbilityOperation.apply(ctx: AbilityContext, unit) -> Array[BattleEvent]`.
- `DealDamageOperation` builds a `DamageRequest`:
  - `FormulaDamage` gives `from_formula(user, unit, formula.evaluate(ctx), ability)`;
  - `AttackDamage` gives `for_attack`-style stat scaling with `percent`.
  - It calls `ctx.services.damage.deal`.
- `AmountFormula.evaluate(ctx) -> int`: the flat value plus Σ `floor(stat(role) × percent / 100)`. Role `self` is the user, read through the user's own registry.
- The handler delegates `validate`, `apply` and `turn_cost` to the service, so validation lives in one place. `apply` re-validates the same way `AttackOrderHandler` does.

- [ ] **Step 1: Failing tests** (engine level: `services.engine.submit`):
  - Strike by a commander (magic 3) hits for `15+9 = 24` before defence, TP goes 10 → 5, and the commander's turn continues because Strike is free.
  - A second Strike with TP 5 is OK; a third gives `NOT_ENOUGH_RESOURCE`.
  - Bombard hits 2 hostiles in the square with `10+6`, and a friendly in the square is untouched.
  - Line Shot hits 2 hostiles at 75 %, energy goes 20 → 5, the cooldown is set and the turn ends.
  - Review Focus 1: each failure mode leaves `side_pool`, energy, cooldowns, `random.draws` and `turns` exactly as before.
  - Review Focus 2: a Strike kill ends the battle in the same submit.
  - `UseAbilityOrder` round-trips through JSON, and so does `AbilityUsedEvent`.
  - Preview equals resolution for a no-crit case.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 7: Grant extra turn
**Files:**
- Modify: `grant_extra_turn_operation.gd`, `sim/turns/turn_state.gd`, `sim/turns/turn_sequencer.gd` if needed.
- Create: `sim/events/extra_turn_granted_event.gd` (`ExtraTurnGrantedEvent`, TYPE `&"extra_turn_granted"`, `unit_id`).
- Modify the codec.
- Test: `tests/sim/abilities/test_extra_turn.gd`.

**Produces:**
- `TurnState.grant_extra_turn(actor_id)` inserts at `index + 1 + _extra_this_turn` (FIFO), and `begin_turn` resets `_extra_this_turn`.
- The sequencer is unchanged: `_advance` already walks the order and skips departed actors.
- The HUD order bar shows the inserted turn, because it reads `turns.remaining()`.

- [ ] **Step 1: Failing tests:**
  - Rally on a friendly unit that already acted: after the commander ends its turn, that unit is active with full move and action; afterwards the round continues with the next unit that was originally scheduled.
  - Rally on a unit that hasn't acted yet: it acts now and again in its normal slot.
  - Two Rallies (`actions_per_turn: 2`) run in the order granted.
  - Review Focus 3: the granted unit dies before its extra turn, and the turn is skipped.
  - The commander's `actions_used` is incremented.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 8: Resurrect
**Files:**
- Modify:
  - `resurrect_operation.gd`;
  - `sim/battle/battle_state.gd` (`revive_unit(corpse, anchor)`, `free_anchor_near(unit, max_distance) -> Vector2i`, returning `Reachability.NO_ANCHOR` when there is none);
  - `sim/turns/turn_state.gd` (`drop_pending(actor_id)`, which removes the id from the rest of the round's order).
- Create: `sim/events/unit_revived_event.gd` (`UnitRevivedEvent`, TYPE `&"unit_revived"`: `unit_id`, `anchor`, `count`, `top_hp`). Register it in the codec.
- Test: `tests/sim/abilities/test_resurrect.gd`.

**Produces:**
- On a living stack: `health.resurrect(amount, hp)` (existing), then emit `UnitHealthChangedEvent.of(unit)`.
- On a corpse:
  - pick the anchor: the corpse's own anchor if free, else `free_anchor_near`;
  - `state.revive_unit(corpse, anchor)` moves the unit from corpses to units, places it on the occupancy map and increments the side's living count;
  - `health.resurrect`;
  - `turns.drop_pending(id)`;
  - emit `UnitRevivedEvent`, then `UnitHealthChangedEvent`.
- `UnitTargeting` with `allow_corpses` resolves `AbilityTarget.unit(id)` against `state.corpse(id)` when there is no living unit. It returns `NO_FREE_SPACE` (Task 3) when no anchor exists.

- [ ] **Step 1: Failing tests:**
  - A damaged stack with 4 of 8 creatures, hp 10, resurrected for 50 HP, has 8 creatures again (capped at `starting_count`).
  - A destroyed stack whose cells are free is revived in place with `count = ceil(amount / hp)`, capped.
  - Its cells are occupied: it is revived at the nearest free anchor, and the exact cell is asserted.
  - No free spot within 3 gives `NO_FREE_SPACE` and nothing is spent.
  - A revived stack does not act again this round even if its slot is later, and it is in next round's order.
  - An ally's corpse gives `INVALID_TARGET`.
  - `unit_revived` survives a JSON round trip.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the full suite; it must be green.

### Task 9: Shipped abilities and determinism
**Files:**
- Create: `data/abilities/{rally,strike,bombard,resurrect,line_shot}.tres`, with the values in the table.
- Modify:
  - `data/commanders/field_commander.tres` (lists the four skills; `tactician` inherits);
  - `data/units/gunship.tres` (adds `line_shot`);
  - `tests/sim/data/test_data_integrity.gd` (a `SIDE` pool cost needs the commander catalog's `tactics_points`);
  - `tests/sim/turns/test_turn_determinism.gd` (a new test function).
- [ ] **Step 1: Failing tests:**
  - the data compiles; the gunship has `line_shot`; the tactician inherits four actives;
  - Review Focus 5: an order log using all five abilities, replayed twice, gives equal events and state. Do not change existing golden values.
- [ ] **Step 2:** Create the data, then run `--import` and the suite. Regenerate the demo with `-s res://tools/generate_demo_content.gd` if the scenario embeds the types.
- [ ] **Step 3:** Run the full suite; it must be green.

### Task 10: Sandbox client: ability bar, targeting, preview, animations
**Files:**
- Modify:
  - `client/battle/sandbox_hud.gd`: an ability button row under `_turn_status`, built in code like `_order_list`; buttons at least 52 px tall for touch;
  - `client/battle/sandbox_controller.gd`: a new `Mode.ABILITY_TARGET` and `Mode.ABILITY_PREVIEW`;
  - `client/battle/highlight_view.gd`: a new `LAYER_ABILITY_AREA` entry in `LAYERS`;
  - `client/battle/units_view.gd`: register `UnitRevivedEvent` → `add_unit(unit, color)`, reusing `_make_unit`; `AbilityUsedEvent` → a short pulse on the affected cells; `ExtraTurnGrantedEvent` → nothing visual (the HUD refresh shows it);
  - `client/battle/battle_sandbox.gd` (wiring).
- Test: `tests/client/test_sandbox_abilities.gd`.

**Produces:**
- `SandboxHud`:
  - `show_abilities(actor, state, services)` lists the active actor's actives as `"<Name> (<cost>)"`;
  - buttons are disabled when `services.abilities.validate`-style checks (costs, action) fail, without needing a target;
  - signal `ability_pressed(ability_id)`;
  - static `describe_ability_cost(ability) -> String`, e.g. `"5 TP"` or `"15 energy, cd 2"`.
- `SandboxController.select_ability(ability_id)` enters `ABILITY_TARGET`:
  - highlight valid targets (units, or every cell for cell targeting);
  - the first tap on a target computes `services.abilities.preview`, shows the area layer and preview text (reuse `describe_preview` per target), and enters `ABILITY_PREVIEW`;
  - a second tap on the same target confirms `[UseAbilityOrder]` through `_confirm`;
  - pressing the button again, or tapping off the board, cancels.
  - It works on a commander's turn (bypassing `_is_commanding`) and on a unit's turn.
- [ ] **Step 1: Failing tests:**
  - on the commander's turn the HUD shows 4 ability buttons, and Strike shows "5 TP";
  - Strike: press, tap an enemy (preview text contains "dmg"), tap again: the enemy's count drops and TP shows 5/10;
  - Line Shot on the gunship's turn: aim at a cell, the area layer has 6 cells, confirm, and the turn passes;
  - Resurrect on a destroyed stack: the unit view exists again (`has_unit`);
  - `describe_ability_cost` wording.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement. Use untyped Arrays for sim objects, and don't edit `.tscn` files.
- [ ] **Step 4:** Run the full suite and the boot check; both must be clean.

### Task 11: CLAUDE.md and final verification
- [ ] **Step 1: CLAUDE.md.** Add an **Abilities** bullet:
  - building blocks: targeting, filter, shape, cost, operation, amounts;
  - `AbilityService` is the one validate / resolve / preview path, used by the handler and client previews;
  - `UseAbilityOrder` and `AbilityTarget`;
  - `actions_per_turn` and the `TurnState` action counter;
  - `ActorAbilityState` and `AbilityCooldownStep`;
  - extra turns via `TurnState.grant_extra_turn`; revive via `BattleState.revive_unit` + `turns.drop_pending`;
  - `DamageRequest` flat amounts and any-actor sources;
  - "new abilities are data; a new block kind is one class".
  
  Update the stale "`StatChangeService` / `DamageRequest` typed to `BattleUnit`" line: `DamageRequest` is generalised now, `StatChangeService` isn't.
- [ ] **Step 2: Final verification:**
  - run `--import`, then the full suite: green, with the count reported and no leaks;
  - the verbose boot is clean;
  - a grep over `godot_files/sim` finds no `push_error` used for expected failures in new code;
  - manual: in the sandbox, the commander casts Strike (free) then Rally, the rallied unit acts, and the gunship fires Line Shot.

## Raised issues (not in M7)
- Charges, per-turn and per-round limits, `ability_used(before)` reactions, auras, ability triggers and AI ability use.
- TP regeneration (the pool regen stat is ready).
- `StatChangeService` is still typed to `BattleUnit`. An `apply_effect` or `modify_stat` operation on commanders needs it generalised first.
- Events are still named `unit_pool_changed` / `unit_stats_changed`; renaming them to `actor_*` is still pending from M6.
- Summons need the battle-wide id allocator. Revive reuses the corpse's id, so it doesn't.
