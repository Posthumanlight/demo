# M13 Deployment Phase ("Turn 0") Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Before round 1, each side can move its units around inside its deploy zone (turn 0), then press Ready. Demo only: the sandbox also gets Add unit and Remove unit buttons during turn 0. An added unit goes on a random free spot in its side's zone.

**Architecture:** Deployment is a **sim phase**. `BattleFactory` copies the scenario's deploy zones into `state.deployment` (`BattleDeployment`). `BattleEngine.start_battle` opens the deployment instead of starting round 1. Sides take turns in ascending side order, using two new orders through the engine: `RedeployOrder` (free and repeatable) and `ConfirmDeploymentOrder`. When the last side confirms, `TurnSequencer` runs the normal battle start: `battle_started`, the battle-start steps (sites are captured under the *final* positions), then round 1. The demo's add and remove do **not** change the sim. They edit the scenario's placements and rebuild the battle through `BattleFactory`. That keeps unit and commander ids, and "initial state + seed + order log", valid.

**Tech Stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1.

**Spec:** This file. On execution it is copied to `docs/superpowers/plans/2026-12-18-m13-deployment-phase.md`; the rules go into the new `docs/design/deployment.md`.

## Context

- Today a battle goes straight from `battle_started` to round 1 (`TurnSequencer.start_battle`). Every order must come from the active actor (`BattleEngine.validate`).
- Deploy zones live only on `BattleScenarioDef.deploy_zones`. Only generated maps have them, and `GeneratedScenarioBuilder` auto-packs the armies there with `DeployPacker`.
- `docs/design/procedural-battle-maps.md` §12 lists "Deployment step: players place their stacks inside their zone before round 1 (async-friendly: placements are submitted like orders, hidden until all sides submit)" as future work. This milestone builds it for hot-seat play. Hiding one side's deployment from the others is left to the server, later.

## Decisions (user)

1. **Sim phase + orders** (not a client-only edit).
2. **Generated maps only.** A scenario without deploy zones skips turn 0 and starts round 1 as it does today. The hand-made demo map is unchanged.
3. **Side by side.** Sides deploy one at a time, each pressing Ready; round 1 starts after the last Ready.
4. **Add unit uses pickers**: unit type (every shipped unit id) and side (the deploying sides), with a fixed count. **Remove** removes the selected unit.

## Decisions (mine, open to correction)

- **Deployment order:** sides that have a zone and at least one living unit, ascending side id.
- **A redeploy is free and can be repeated.** One tap on a legal cell moves the unit there (no second confirming tap). The destination footprint must lie entirely inside the side's zone, in bounds, on passable ground, and free of other units (the unit's own cells count as free). There is no swapping of units.
- **For a unit larger than 1x1**, the tapped cell is the anchor if that anchor is legal. Otherwise it is the first legal anchor (row-major) whose footprint covers the tapped cell.
- **Redeploys do not capture sites.** It is a separate `unit_redeployed` event, not `unit_moved`, so the objective capture listener ignores it. Sites are captured once, at battle start, under the final positions (`ObjectiveStartStep`, unchanged).
- **During turn 0**, battle orders (move, attack, end turn, ability) fail with the existing `BATTLE_NOT_STARTED`. After turn 0, deployment orders fail with the new `NOT_DEPLOYING`.
- **Demo add/remove rebuilds the battle.** Every unit keeps its current position (placements are re-anchored from the live state). **Turn 0 restarts from the first side**, so Ready flags are cleared. The count of an added unit is `DEFAULT_COUNT := 5`.
- **The last unit of a side can't be removed.** Otherwise the battle would end the moment it starts.
- **Random placement** uses a sandbox-owned `RandomNumberGenerator` seeded with the battle seed. It never uses `state.random`, which stays reserved for sim rules.
- **Work happens on branch `m13-deployment-phase`**, with one commit per task.

## Global Constraints

- Sim code (`sim/`) extends `RefCounted`/`Resource`, never `Node`. It has no `Time`, `OS`, floats or global RNG. Iterate collections in sorted order.
- Expected failures return `OrderResult` / `SimResult` codes, never `push_error`.
- Never renumber `OrderResult.Code`; new codes are appended: `NOT_DEPLOYING = 24`, `NOT_DEPLOYING_SIDE = 25`, `OUTSIDE_DEPLOY_ZONE = 26`.
- Every new order and event is registered in `BattleOrderCodec` / `BattleEventCodec`; `test_codecs.gd` enforces this.
- Leak traps:
  - A script never names its own `class_name` in its instance methods.
  - Sim subclasses use bare `new(...)` in their static `from_dict`.
  - Node scripts never hold typed arrays of sim classes; use an untyped `Array`.
- Everything works by touch: taps only, no hover or right-click, buttons at least `SandboxHud.BUTTON_HEIGHT` (52) tall.
- No `.tscn` edits. The new client nodes are built in code, as the HUD panels are.
- `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`. After adding `class_name` scripts, run `& $g --headless --path godot_files --import` before running the tests.

## Review Focus

1. **2x2 and 3x3 units at a zone edge:** a tap near the edge must never produce an anchor whose footprint leaves the zone (Tasks 3 and 7).
2. **Ready, Add, Remove or Generate pressed while events are animating:** ignored, with a message; there must never be two live controllers (Tasks 7 and 8).
3. **Removing a side's last unit:** refused with a message; the battle is not rebuilt (Task 8).
4. **Add when the zone is full:** a "no room" message; the battle is not rebuilt (Task 8).
5. **Generate pressed during turn 0:** the old deployment controller is freed, and the new battle opens its own turn 0 (Task 7).

---

## File Structure

**Sim (new: `godot_files/sim/deployment/`)**

| File | Responsibility |
|---|---|
| `battle_deployment.gd` | `BattleDeployment`: plain data with each side's zone, the deploying order, the current index and Ready flags. Changed only by `TurnSequencer` (open/advance/finish) and `ConfirmDeploymentHandler` (mark ready). |
| `deployment_rules.gd` | `DeploymentRules` (statics): the **one** definition of a legal redeploy (`check_redeploy`, `check_side`, `legal_anchors`). Used by the handlers, the client highlights and the demo's random add. |
| `order_phase.gd` | `OrderPhase`: constants `BATTLE := &"battle"` and `DEPLOYMENT := &"deployment"`. |
| `redeploy_order.gd` / `redeploy_order_handler.gd` | Moves one unit inside its zone. |
| `confirm_deployment_order.gd` / `confirm_deployment_handler.gd` | Marks a side Ready. |
| `godot_files/sim/events/unit_redeployed_event.gd`, `deployment_turn_started_event.gd`, `deployment_confirmed_event.gd` | The new events. |

**Sim (modified)**
- `sim/grid/footprint.gd`: add `union` (moved from `SandboxController._footprint_union`).
- `sim/data/deploy_zone.gd`: add `contains_footprint`.
- `sim/battle/battle_state.gd`:
  - `_can_place` becomes public `can_place`;
  - add `var deployment: BattleDeployment`.
- `sim/battle/battle_factory.gd`:
  - builds `state.deployment`;
  - `_validate_in_zone` uses `DeployZone.contains_footprint`.
- `sim/orders/battle_order_handler.gd`: add `phase()`.
- `sim/orders/battle_order_processor.gd`: add `phase_of()`.
- `sim/orders/order_result.gd`: three new codes.
- `sim/battle/battle_engine.gd`: phase-aware `validate` and `start_battle`.
- `sim/turns/turn_sequencer.gd`:
  - add `open_deployment`;
  - `after_action` advances the deployment.
- `sim/battle/battle_services.gd`: register the two handlers.
- Codecs: `sim/orders/battle_order_codec.gd`, `sim/events/battle_event_codec.gd`.

**Client (new)**

| File | Responsibility |
|---|---|
| `client/input/tap_detector.gd` | `TapDetector`: press → release within slop = a tap; `cancel()`. Extracted from `SandboxController` (DRY for both controllers). |
| `client/battle/order_runner.gd` | `OrderRunner.submit_all(engine, state, orders: Array) -> OrderRunner.Outcome` (`events`, `rejection`). Extracted from `SandboxController._confirm`. |
| `client/units/animations/redeploy_animation.gd` | `RedeployAnimation` for `unit_redeployed`: a short hop to the new anchor. |
| `client/battle/deployment_controller.gd` | `DeploymentController` (Node): turn-0 taps, highlights and Ready, all through the engine. |
| `client/battle/deployment_panel.gd` | `DeploymentPanel` (VBoxContainer, built in code): the side banner, Ready, and the demo's type/side pickers with Add/Remove. |
| `client/battle/sandbox_army_editor.gd` | `SandboxArmyEditor` (statics, demo only): re-anchors placements from the live state, adds at a random legal anchor, removes. |

**Client (modified)**
- `client/battle/sandbox_controller.gd`: uses `TapDetector`, `OrderRunner` and `Footprint.union`; no behaviour change.
- `client/battle/battle_sandbox.gd`: turn-0 branch, controller hand-off, add/remove wiring.
- `client/battle/sandbox_hud.gd`: hosts the `DeploymentPanel`; `show_deployment(on)`.
- `client/units/animations/unit_event_animations.gd`: one line for `RedeployAnimation`.

**Docs**
- New `docs/design/deployment.md`.
- Updates:
  - `docs/design/README.md`: new row;
  - `procedural-battle-maps.md` §12: the hot-seat step is implemented, hidden submissions are future work;
  - `combat-overview.md` §4: "Turn 0: deployment" before battle start;
  - `turn-order-and-actions.md`: the deployment phase before round 1;
  - `CLAUDE.md`: a short **Deployment** bullet under "Battle sim".

---

### Task 0: Branch and save the plan

- [ ] `git switch -c m13-deployment-phase`
- [ ] Copy this file to `docs/superpowers/plans/2026-12-18-m13-deployment-phase.md` and commit it on its own: `git add -- <path> && git commit -m "m13: deployment phase plan" -- <path>`.

### Task 1: Shared geometry and placement helpers (DRY refactor, TDD)

**Files:**
- Modify:
  - `sim/grid/footprint.gd`
  - `sim/data/deploy_zone.gd`
  - `sim/battle/battle_state.gd`
  - `sim/battle/battle_factory.gd`
  - `client/battle/sandbox_controller.gd`
- Test:
  - `tests/sim/grid/test_footprint.gd` (add to it, or create it if missing)
  - `tests/sim/data/test_deploy_zone.gd`

**Interfaces (produces):**
- `Footprint.union(anchors: Array[Vector2i], size: int, exclude: Array[Vector2i] = []) -> Array[Vector2i]`: first-seen order, no duplicates, cells in `exclude` left out.
- `DeployZone.contains_footprint(anchor: Vector2i, size: int) -> bool`
- `BattleState.can_place(anchor: Vector2i, size: int, ignore_id: int) -> bool`: renamed from `_can_place`; `free_anchor_near` calls it.

- [ ] **Write failing tests:**
  - `test_union_dedups_overlapping_footprints`: anchors `[(0,0),(1,0)]`, size 2, gives 6 cells.
  - `test_union_skips_excluded`
  - `test_contains_footprint_inside` / `_straddling_edge_is_false`: a 2×3 zone; a 2x2 at its last column gives `false`.
  - `test_can_place_ignores_own_cells` (a `BattleBuilder` state).
- [ ] Run `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors -gselect=test_footprint.gd` (and the same for `test_deploy_zone.gd`). Expect FAIL (method not found).
- [ ] Implement the changes. In `BattleFactory._validate_in_zone`, call `zone.contains_footprint(placement.anchor, type.size)`. In `SandboxController`, remove `_footprint_union` and call `Footprint.union`.
- [ ] Run those files plus the full suite. Expect PASS, with factory and sandbox tests unchanged.
- [ ] Commit: "m13: Footprint.union, DeployZone.contains_footprint, BattleState.can_place".

### Task 2: `BattleDeployment` built by the factory (TDD)

**Files:**
- Create: `sim/deployment/battle_deployment.gd`
- Modify:
  - `sim/battle/battle_state.gd` (`var deployment: BattleDeployment`, never null; empty when there are no zones)
  - `sim/battle/battle_factory.gd`
- Test: `tests/sim/deployment/test_battle_deployment.gd`

**Interfaces (produces), `BattleDeployment extends RefCounted`:**
- `static func from_zones(zones: Array[DeployZone]) -> BattleDeployment`: keeps each side's zone.
- `has_zones() -> bool`
- `is_pending() -> bool`: has zones, not finished, not open yet.
- `is_open() -> bool`
- `is_finished() -> bool`
- `current_side() -> int`: 0 when not open.
- `sides() -> PackedInt32Array`: the deploying order, fixed by `open`.
- `zone_for(side: int) -> DeployZone`: null if none.
- `open(p_sides: PackedInt32Array) -> void`
- `mark_ready(side: int) -> void`
- `is_ready(side: int) -> bool`
- `advance() -> int`: the next side, or 0 when every side is ready; then `finish()`.
- `finish() -> void`

- [ ] **Write failing tests:**
  - `test_scenario_without_zones_has_no_pending_deployment`: `BattleBuilder` without `deploy_zone`, so `state.deployment.has_zones() == false` and `is_pending() == false`.
  - `test_zones_are_kept_per_side`: one zone for sides `[1,2]` and one for `[3]`; `zone_for(2) == zone_for(1)` and `zone_for(3).cells` as given.
  - `test_open_advance_finish`: `open([1,3])`, `current_side()==1`, `mark_ready(1)`, `advance()==3`, `mark_ready(3)`, `advance()==0`, `is_finished()`.
- [ ] Run (`-gselect=test_battle_deployment.gd`). Expect FAIL.
- [ ] Implement. `BattleFactory` sets `state.deployment = BattleDeployment.from_zones(scenario.deploy_zones)` right after creating the state.
- [ ] Run `--import`, then the file and the full suite. Expect PASS.
- [ ] Commit: "m13: BattleDeployment in BattleState".

### Task 3: `DeploymentRules`, the one legality check (TDD)

**Files:**
- Create: `sim/deployment/deployment_rules.gd`
- Modify: `sim/orders/order_result.gd` (codes 24–26)
- Test: `tests/sim/deployment/test_deployment_rules.gd`

**Interfaces (produces), statics:**
- `check_side(state: BattleState, side: int) -> OrderResult`: `NOT_DEPLOYING` if `!state.deployment.is_open()`; `NOT_DEPLOYING_SIDE` if `side != current_side()`.
- `check_redeploy(state: BattleState, unit_id: int, anchor: Vector2i) -> OrderResult`, checked in this order:
  1. `UNKNOWN_UNIT`
  2. `check_side(unit.side)`
  3. `OUTSIDE_DEPLOY_ZONE` (not `zone.contains_footprint`)
  4. `BLOCKED` (not `state.can_place(anchor, size, unit_id)`)
- `legal_anchors(state: BattleState, side: int, size: int, ignore_id: int = -1) -> Array[Vector2i]`: zone cells used as anchors, sorted by y then x, keeping those that are `contains_footprint` and `can_place`. It does not need the zone to be open (the demo add uses it).
- `anchor_covering(state: BattleState, unit: BattleUnit, cell: Vector2i) -> Vector2i`: `cell` if it is legal, else the first legal anchor whose footprint contains `cell`, else `Reachability.NO_ANCHOR`.

- [ ] **Write failing tests.** Use an ASCII map with a 3-column zone for side 1 and an opposite zone for side 2; a 2x2 unit with `[Big]`. Open the deployment by hand in the test with `state.deployment.open([1,2])`.
  - `test_legal_redeploy_inside_zone_is_ok`
  - `test_outside_zone_rejected`: code `OUTSIDE_DEPLOY_ZONE`.
  - `test_2x2_straddling_zone_edge_rejected` (Review Focus 1)
  - `test_occupied_rejected_but_own_cells_free`: shift a 2x2 unit by one cell is OK; onto a friendly unit gives `BLOCKED`.
  - `test_impassable_rejected`
  - `test_other_sides_unit_rejected`: code `NOT_DEPLOYING_SIDE`.
  - `test_not_open_rejected`: code `NOT_DEPLOYING`.
  - `test_legal_anchors_sorted_and_all_valid`: every result passes `check_redeploy`, sorted `(y, x)`.
  - `test_anchor_covering_picks_covering_anchor_for_2x2_at_edge`: tapping the zone's last column gives an anchor one column further in.
- [ ] Run (`-gselect=test_deployment_rules.gd`). Expect FAIL.
- [ ] Implement.
- [ ] Run the file and the full suite. Expect PASS.
- [ ] Commit: "m13: DeploymentRules".

### Task 4: Orders, handlers, events, codecs, order phase (TDD)

**Files:**
- Create:
  - `sim/deployment/order_phase.gd`
  - `sim/deployment/redeploy_order.gd`
  - `sim/deployment/redeploy_order_handler.gd`
  - `sim/deployment/confirm_deployment_order.gd`
  - `sim/deployment/confirm_deployment_handler.gd`
  - `sim/events/unit_redeployed_event.gd`
  - `sim/events/deployment_turn_started_event.gd`
  - `sim/events/deployment_confirmed_event.gd`
- Modify:
  - `sim/orders/battle_order_handler.gd`
  - `sim/orders/battle_order_processor.gd`
  - both codecs
  - `sim/battle/battle_services.gd`
- Test: `tests/sim/deployment/test_deployment_orders.gd` (the handlers through `services.processor`); `test_codecs.gd` picks the new types up automatically.

**Interfaces (produces):**
- `BattleOrderHandler.phase() -> StringName`: default `OrderPhase.BATTLE`; both new handlers return `OrderPhase.DEPLOYMENT`.
- `BattleOrderProcessor.phase_of(order: BattleOrder) -> StringName`: `OrderPhase.BATTLE` for unsupported orders.
- `RedeployOrder.new(unit_id: int, anchor: Vector2i)`, `TYPE := &"redeploy"`, `actor_id()` = unit_id. Payload `{"unit", "anchor"}` via `SimCodec.encode_cell`.
- `ConfirmDeploymentOrder.new(side: int)`, `TYPE := &"confirm_deployment"`, `actor_id()` = `TurnState.NO_ACTOR` (the order belongs to a side; doc comment says so). Payload `{"side"}`.
- `UnitRedeployedEvent.new(unit_id: int, from: Vector2i, to: Vector2i)`, `TYPE := &"unit_redeployed"`, `source_unit_id()` = unit_id.
- `DeploymentTurnStartedEvent.new(side: int)`, `TYPE := &"deployment_turn_started"`.
- `DeploymentConfirmedEvent.new(side: int)`, `TYPE := &"deployment_confirmed"`.
- `RedeployOrderHandler`:
  - `validate` = `DeploymentRules.check_redeploy`;
  - `apply` = `state.move_unit` and returns `[UnitRedeployedEvent]`;
  - `turn_cost` = default (nothing).
- `ConfirmDeploymentHandler`:
  - `validate` = `DeploymentRules.check_side(order.side)`;
  - `apply` = `state.deployment.mark_ready(side)` and returns `[DeploymentConfirmedEvent]`.

- [ ] **Write failing tests:**
  - `test_redeploy_moves_unit_and_occupancy`: anchor updated, old cells free, event `from` / `to`.
  - `test_rejected_redeploy_leaves_state_untouched`
  - `test_confirm_marks_ready`
  - `test_phase_of_deployment_orders_is_deployment`, `test_phase_of_move_is_battle`.
  - Round-trip `to_dict` / `from_dict` of the two orders and three events.
- [ ] Run (`-gselect=test_deployment_orders.gd`) and `-gselect=test_codecs.gd`. Expect FAIL.
- [ ] Implement, then register: the handlers in `BattleServices.create_default`, the orders in `BattleOrderCodec.create_default`, the events in `BattleEventCodec.create_default`.
- [ ] Run `--import`, then the file, `test_codecs.gd` and the full suite. Expect PASS.
- [ ] Commit: "m13: redeploy and confirm-deployment orders and events".

### Task 5: Engine and sequencer flow (turn 0 → battle start) and the design doc (TDD)

**Files:**
- Modify:
  - `sim/battle/battle_engine.gd`
  - `sim/turns/turn_sequencer.gd`
- Create: `docs/design/deployment.md`
- Update:
  - `docs/design/README.md`
  - `combat-overview.md` §4
  - `turn-order-and-actions.md`
  - `procedural-battle-maps.md` §12
- Test: `tests/sim/deployment/test_deployment_flow.gd` (through `services.engine` only).

**Interfaces (produces):**
- `TurnSequencer.open_deployment(state) -> Array[BattleEvent]`: `deployment.open(sides)`, where sides are those with a zone and `state.side_in_battle(side)`, ascending. Returns `[DeploymentTurnStartedEvent(first)]`. If no side qualifies: `finish()` and return `start_battle(state)`.
- `TurnSequencer.after_action`: **before** the existing early return, `if state.deployment.is_open() and state.deployment.is_ready(current)`, then `advance()`. The next side appends `DeploymentTurnStartedEvent`. Otherwise (`0`) `finish()` and append `start_battle(state)`. Return. Still idempotent.
- `BattleEngine.start_battle`:
  - returns `[]` if started or the deployment is open;
  - if `state.deployment.is_pending()`, returns `_settle(state, _sequencer.open_deployment(state))`;
  - otherwise as today.
- `BattleEngine.validate`: after the over check, `if _processor.phase_of(order) == OrderPhase.DEPLOYMENT: return _processor.validate(state, order)` (the handler checks the phase and side through `DeploymentRules`). The battle-order path is unchanged, so during turn 0 battle orders still fail with `BATTLE_NOT_STARTED`. Update the engine's header comment.

- [ ] **Write failing tests.** The builder has two zones, side 1 W and side 2 E, and an objective site inside side 1's zone, reachable by one redeploy.
  - `test_no_zones_starts_round_1_as_before`
  - `test_start_with_zones_opens_turn_0_for_side_1`: events `== [deployment_turn_started(1)]`, `turns.has_started() == false`.
  - `test_battle_orders_rejected_during_turn_0`: `MoveOrder` / `EndTurnOrder` give `BATTLE_NOT_STARTED`.
  - `test_side_2_cannot_redeploy_during_side_1`: `NOT_DEPLOYING_SIDE`.
  - `test_redeploy_does_not_capture_site`: there is no `site_captured` in the redeploy's events.
  - `test_confirm_side_1_hands_turn_0_to_side_2`: events `[deployment_confirmed(1), deployment_turn_started(2)]`; side 1's redeploy now fails.
  - `test_last_confirm_starts_battle_with_final_positions`: the events contain, in order, `deployment_confirmed(2)`, `battle_started`, `site_captured` (for the unit redeployed onto the site), `round_started(1)`, `turn_started`. `turns.round_number == 1`.
  - `test_redeploy_after_turn_0_rejected`: `NOT_DEPLOYING`.
  - `test_start_battle_twice_during_turn_0_returns_nothing`
  - `test_replay_is_deterministic`: the same order log (redeploys, confirms, a move, an attack) applied twice from the same seed gives equal anchors, `round_number`, active id and HP.
- [ ] Run (`-gselect=test_deployment_flow.gd`). Expect FAIL.
- [ ] Implement.
- [ ] Run the full suite. Fix `tests/sim/mapgen/test_generated_scenario.gd` if it expects round 1 straight after `start_battle`, using a local helper that confirms every side. Expect PASS, with the number of tests that ran checked in the summary.
- [ ] Write `docs/design/deployment.md`:
  - purpose;
  - when turn 0 happens (the scenario has zones);
  - side order;
  - redeploy legality (`DeploymentRules`);
  - Ready;
  - what battle start does afterwards (capture under the final positions);
  - order and event table with error codes;
  - *Future*: hidden simultaneous submissions on the server, AI deployment, unit swaps.
  
  Add the README row and the cross-links listed above.
- [ ] Commit: "m13: deployment phase in the engine and sequencer + design doc".

### Task 6: Client refactors, `TapDetector` and `OrderRunner` (TDD, no behaviour change)

**Files:**
- Create:
  - `client/input/tap_detector.gd`
  - `client/battle/order_runner.gd`
- Modify: `client/battle/sandbox_controller.gd`
- Test:
  - `tests/client/test_tap_detector.gd`
  - `tests/client/test_order_runner.gd`

**Interfaces (produces):**
- `TapDetector extends RefCounted`, with `const TAP_SLOP_PX := 10.0`:
  - `feed(event: InputEvent) -> bool`: true when a left press and release land within the slop;
  - `var tap_position: Vector2`;
  - `cancel() -> void`.
- `OrderRunner extends RefCounted`, `static submit_all(engine: BattleEngine, state: BattleState, orders: Array) -> OrderRunner.Outcome`. The inner class `Outcome` has `events: Array[BattleEvent]` and `rejection: String`. It stops at the first rejection, and an `OrderInterruptedEvent` sets the rejection to `"<Stage> interrupted: <reason>"` (moved from `_confirm`).

- [ ] **Write failing tests:**
  - `test_press_release_in_slop_is_tap`
  - `test_drag_is_not_tap`
  - `test_cancel_drops_press`
  - `test_runner_stops_at_first_rejection`: two `EndTurnOrder`s for the same actor; the second is rejected and its message is returned.
  - `test_runner_reports_interruption`: reuse the setup of the existing interrupted-attack test.
- [ ] Run. Expect FAIL.
- [ ] Implement. `SandboxController` uses `_taps: TapDetector` in `_unhandled_input` and `cancel_tap()`, and `OrderRunner.submit_all` in `_confirm`.
- [ ] Run the full suite; all `tests/client/test_sandbox_*.gd` stay green. Expect PASS.
- [ ] Commit: "m13: extract TapDetector and OrderRunner".

### Task 7: Turn-0 UI in the sandbox (TDD on the scene)

**Files:**
- Create:
  - `client/units/animations/redeploy_animation.gd`
  - `client/battle/deployment_controller.gd`
  - `client/battle/deployment_panel.gd`
- Modify:
  - `client/units/animations/unit_event_animations.gd`
  - `client/battle/sandbox_hud.gd`
  - `client/battle/battle_sandbox.gd`
  - `tests/client/test_sandbox_mapgen.gd`
- Test: `tests/client/test_sandbox_deployment.gd`

**Interfaces (produces):**
- `RedeployAnimation extends EventAnimation`: `event_type()` is `UnitRedeployedEvent.TYPE`. It tweens the view to `stage.position_for(id, to)` over about 0.2 s with a small vertical hop, and plays no clip.
- `DeploymentController extends Node`:
  - Signals:
    - `selection_changed(unit: BattleUnit)`
    - `side_changed(side: int)`
    - `order_rejected(message: String)`
    - `finished` (emitted after the battle-start events have played)
  - `setup(state, services, events: BattleEventPlayer, highlights: HighlightView, camera: Camera3D)`
  - `open()`: plays `services.engine.start_battle(state)`.
  - `confirm_side()`: submits `ConfirmDeploymentOrder(current_side)` via `OrderRunner`.
  - `is_busy() -> bool`
  - `selected_unit_id() -> int`
  - `cancel_tap()`
  - Taps go through `TapDetector`. Tapping a unit of the deploying side selects it. Tapping another unit inspects it (`selection_changed` only). Tapping a cell with a unit selected uses `DeploymentRules.anchor_covering`, then `RedeployOrder`; no anchor gives an `order_rejected` message.
  - Highlights:
    - `LAYER_DEPLOY`: the current side's zone;
    - `LAYER_REACH`: `Footprint.union(DeploymentRules.legal_anchors(...), size)`;
    - `LAYER_SELECTION`: the selected unit.
- `DeploymentPanel extends VBoxContainer`, code-built:
  - Signals:
    - `ready_pressed`
    - `add_requested(unit_id: StringName, side: int)`
    - `remove_requested`
  - `show_side(side: int, palette: SidePalette)`
  - `set_unit_ids(ids: Array[StringName])`
  - `set_sides(sides: PackedInt32Array)`
  - The demo controls (Task 8) live in a "Demo" sub-box so they can be hidden.
- `SandboxHud`: `var deployment_panel: DeploymentPanel` (in the left column), `show_deployment(on: bool)`. The turn and ability panels hide while it is on.
- `BattleSandbox.start_battle`:
  - after the views and `events` are built, frees any previous `DeploymentController` and `SandboxController`;
  - `if state.deployment.is_pending()`, it calls `_begin_deployment(events)`; else `_begin_battle(events)`;
  - `_begin_battle` is the existing controller-creation block, extracted unchanged;
  - `DeploymentController.finished` hides the panel, frees the deployment controller and calls `_begin_battle(events)`. `SandboxController.start_battle()` then gets `[]` from the engine (already started) and syncs to the first turn, so no change is needed there;
  - `_on_generate_requested` refuses while `DeploymentController.is_busy()` (Review Focus 2).

- [ ] **Write failing scene tests** (`test_sandbox_deployment.gd`, structured like `test_sandbox_mapgen.gd`):
  - `test_hand_made_map_has_no_turn_0`: no `DeploymentController` node, round 1.
  - `test_generate_opens_turn_0_for_side_1`: the panel is visible, `sandbox.state.turns.has_started() == false`, `current_side() == 1`.
  - `test_tap_own_unit_then_legal_cell_redeploys`: simulate taps through `CellPicker`-projected screen points (reuse the helper the attack tests use). The unit's anchor changes and stays inside the zone.
  - `test_tap_2x2_at_zone_edge_stays_inside` (Review Focus 1), if the demo army has a 2x2 unit; otherwise build the state with `BattleBuilder` and a unit with `[Big]`.
  - `test_ready_twice_starts_round_1_and_hands_over`: `SandboxController` exists, the panel is hidden, `round_number == 1`.
  - `test_generate_during_turn_0_restarts_cleanly` (Review Focus 5): exactly one `DeploymentController` child, `current_side() == 1`.
- [ ] Run (`-gselect=test_sandbox_deployment.gd`). Expect FAIL.
- [ ] Implement. Update `test_sandbox_mapgen.gd`: after `_generate`, the helper `_finish_deployment()` presses Ready for each side and waits until `SandboxController` is idle.
- [ ] Run `--import`, then the file, then the full suite. Expect PASS.
- [ ] Commit: "m13: turn-0 deployment UI in the sandbox".

### Task 8: Demo add/remove units (TDD)

**Files:**
- Create: `client/battle/sandbox_army_editor.gd`
- Modify:
  - `client/battle/deployment_panel.gd` (the Demo box)
  - `client/battle/battle_sandbox.gd`
  - `docs/design/deployment.md` (a "Sandbox demo" section)
  - `docs/design/combat-map.md` §14 (one line)
- Test:
  - `tests/client/test_sandbox_army_editor.gd` (pure)
  - extend `tests/client/test_sandbox_deployment.gd`

**Interfaces (produces), `SandboxArmyEditor extends RefCounted`, statics, with `const DEFAULT_COUNT := 5`:**
- `current_scenario(scenario: BattleScenarioDef, state: BattleState) -> BattleScenarioDef`: a new scenario with the same map, zones, alliances, commanders and objectives. Placement `i` is re-anchored to living unit `i + 1`'s anchor. The input is never mutated.
- `add_unit(scenario, state, def: UnitDef, side: int, rules: RulesData, rng: RandomNumberGenerator) -> SimResult`:
  - the size comes from `rules.unit_types.get_type(def)`;
  - `anchors := DeploymentRules.legal_anchors(state, side, size)`;
  - if there are none, fail `"No room for %s in side %d's deploy zone."` (Review Focus 4);
  - otherwise append `UnitPlacement.create(def, side, anchors[rng.randi_range(0, anchors.size() - 1)], DEFAULT_COUNT)` to `current_scenario`.
- `remove_unit(scenario, state, unit_id: int) -> SimResult`:
  - fail `"A side needs at least one unit."` if the unit's side has one living unit (Review Focus 3);
  - else `current_scenario` without placement `unit_id - 1`.
- `DeploymentPanel` Demo box:
  - type picker ◀ name ▶ over `set_unit_ids` (from `ContentIndex.paths_by_stem("res://data/units/")`, sorted by `String`);
  - side picker ◀ N ▶ over `set_sides(state.deployment.sides())`;
  - an **Add unit** and a **Remove selected** button, each `BUTTON_HEIGHT` tall.
- `BattleSandbox`:
  - `_army_rng := RandomNumberGenerator.new()`, its seed set to the battle seed in `start_battle`;
  - on `add_requested`: load the `UnitDef` by id through the `ContentIndex` path, call `SandboxArmyEditor.add_unit`; on ok, `start_battle(result.value, _battle_seed)`; on fail, `_hud.show_message`;
  - on `remove_requested`: with no selection, the message "Select a unit to remove."; otherwise `remove_unit`, then rebuild or show the message;
  - both are ignored while `DeploymentController.is_busy()`.

- [ ] **Write failing tests:**
  - Pure:
    - `test_current_scenario_reanchors_from_state`: after a redeploy, placement 0's anchor equals unit 1's anchor; the original scenario is unchanged.
    - `test_add_places_inside_zone_on_free_cells`: seeded rng; the new placement passes `BattleFactory.from_scenario` (zone rule, no overlap).
    - `test_add_is_deterministic_for_a_seed`
    - `test_add_fails_when_zone_full`: a 1-cell zone that is already occupied.
    - `test_remove_drops_placement`
    - `test_remove_last_unit_of_side_refused`
  - Scene:
    - `test_add_button_adds_unit_in_turn_0`: unit count +1, still turn 0, `current_side() == 1`.
    - `test_remove_selected_unit`: count −1.
    - `test_remove_with_nothing_selected_shows_message`
- [ ] Run (`-gselect=test_sandbox_army_editor.gd` and `test_sandbox_deployment.gd`). Expect FAIL.
- [ ] Implement.
- [ ] Run `--import`, then both files, then the full suite. Expect PASS.
- [ ] Commit: "m13: demo add/remove units during deployment".

### Task 9: CLAUDE.md and the final verification

- [ ] Add a **Deployment** bullet to `CLAUDE.md` "Battle sim":
  - `state.deployment` (`BattleDeployment`), and `DeploymentRules` as the only redeploy legality;
  - `RedeployOrder` / `ConfirmDeploymentOrder` are `OrderPhase.DEPLOYMENT` handlers;
  - `TurnSequencer.open_deployment`, and battle start after the last Ready;
  - `unit_redeployed` does not capture;
  - demo add/remove rebuilds through `SandboxArmyEditor`.
- [ ] Full GUT run: `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`. Expect 0 failures, a higher test count than before, and no "ObjectDB instances were leaked".
- [ ] Run each new test file alone with `-gselect=` (leaks can show only in isolation).
- [ ] Boot check: `& $g --headless --path godot_files --verbose --quit-after 120`. Expect no "leaked at exit".
- [ ] Manual check: run `& $g --path godot_files`, then:
  1. Generate a map: the deployment panel shows side 1.
  2. Tap a unit and a green cell: the unit hops.
  3. Add a unit, remove a unit; turn 0 restarts from side 1 with the positions kept.
  4. Ready for side 1, then side 2: round 1 starts and site markers reflect the final positions.
  5. The hand-made map still starts in round 1.
- [ ] Use superpowers:requesting-code-review on the branch, then superpowers:finishing-a-development-branch.
- [ ] Commit: "m13: CLAUDE.md deployment notes".
