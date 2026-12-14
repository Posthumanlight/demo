# Milestone 8: Victory Points Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (recommended, see "Execution: subagents or native" at the end) or superpowers:executing-plans. Steps use checkboxes (`- [ ]`). At execution start, copy this plan to `docs/superpowers/plans/2026-12-14-m8-victory-points.md`.

## Context

Today a battle ends only when one alliance is the last standing (`LastAllianceStanding`). [objectives-and-victory.md](docs/design/objectives-and-victory.md) already sketches victory points (VP), objectives, a VP cap and a round limit, all marked *Future*.

M8 makes VP real:
1. **Objective site tiles** on the grid.
2. **One primary objective per army**, set in the scenario for now (the player will choose it later). There are two primaries:
   - **Take sites**: VP each round for every site the army's alliance owns.
   - **Destroy the enemy**: VP for every hostile stack the army destroys.
3. **Random secondary missions**, dealt from the seeded battle RNG:
   - take a specific site;
   - destroy an enemy unit of a specific **type**;
   - destroy an enemy unit with a specific **tag**.
4. VP decide the battle through a **VP cap** and a **round limit**.

**Outcome:** VP are data-driven and deterministic, and the server can rebuild them. They work in the sandbox: site markers, a VP panel and mission cards.

**Goal:** sites, primaries, secondaries and VP endings built on the existing turn, trigger and victory systems.

**Architecture:**
- **Objective definitions are Resources that are both data and evaluator**, like `Condition` and the M7 ability blocks.
- **The battle's objective state is plain, serializable data** in `state.objectives`, like `BattleTriggers`.
- **One stateless `ObjectiveService`** does every capture, score, deal and discard.
- Two hooks feed it:
  - event reactions come from an `ObjectiveTriggerProvider` plugged into the existing `TriggerRegistry`;
  - start-of-battle and end-of-round work comes from new `BattleStartStep` / `RoundEndStep` hooks on `TurnSequencer`.
- VP endings are two new `VictoryCondition`s.

**Tech Stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1.

## Decisions (Q&A, 2026-12-14)
- **Capture is sticky and happens on entering.**
  - A unit captures a site when its footprint **covers the site tile at the end of a move**. That means the final anchor of `unit_moved`; passing through on the way doesn't count.
  - Being **revived** onto the tile also captures it, and so does **starting the battle** on it.
  - The site stays owned until another side captures it.
  - A site is **one tile**, and only a unit **on** that tile counts. Occupancy allows one unit per tile, so a site can never be contested.
- **Destroy the enemy** scores a fixed VP for **each hostile stack destroyed** (`unit_died`).
- **VP endings:**
  - **VP cap**: the first alliance to reach it wins.
  - **Round limit**: when the last round ends, the alliance with the most VP wins; equal VP is a draw.
  - Both are optional per scenario; 0 means off. Last alliance standing still applies.
- **Secondaries: a hand of 2, refilled.**
  - Each side starts with 2 random secondaries.
  - Completing one scores it once and deals a replacement from `state.random`.
- **VP belong to sides, and the alliance total is their sum.** The HUD and the result show the **alliance total**, with the per-side split in a tap-to-open breakdown (touch: no hover).
- **Each army scores only from its own objectives.** A "destroy" army gets no primary VP for sites.
- **Kill credit goes to the killer's own side only:** the side's units and its commander (`unit_died.killer_id`). An ally's kill scores for the ally.
- **The "unit type" secondary comes in two kinds:**
  - **by tag**: `TagQuery`, following the tags-only rule;
  - **by exact unit type id**: a variant doesn't count, so a Veteran Trooper is not a Trooper.

  Exact type is the **one documented exception** to CLAUDE.md's "never a unit-type id" rule: an objective may name a type as content identity. Movement, damage and other rules still use tags.

### My calls (correct me if wrong)
- **Demo numbers:**

  | Objective | Kind | Category | VP |
  |---|---|---|---|
  | `take_sites` "Take and hold" | `HoldSitesObjective` | primary | 5 per site owned by the alliance at each round end |
  | `destroy_enemy` "Destroy the enemy" | `DestroyUnitsObjective` | primary | 10 per hostile stack the side destroys |
  | `secure_site` "Secure {site}" | `TakeSiteObjective` | secondary | 15 |
  | `hunt_type` "Destroy an enemy {type}" | `DestroyUnitTypeObjective` | secondary | 20 |
  | `hunt_tag` "Destroy an enemy [{tag}]" | `DestroyTaggedObjective` (candidate tags: infantry, vehicle, aircraft) | secondary | 15 |

- **Demo scenario:**
  - 3 sites: A (west), B (centre), C (east), on passable tiles chosen in Task 8.
  - Primaries: side 1 `take_sites`, side 2 `destroy_enemy`, side 3 `take_sites`.
  - VP cap 60, round limit 8, hand size 2.
- **Site ownership is stored as `owner_side`.** Alliance ownership is derived through `SideRelations`. An ally stepping on your alliance's site moves it to the ally's side: `site_captured` fires, the alliance total doesn't change, and it can complete the ally's "secure" mission.
- **Every side whose primary is `take_sites` scores for each site its alliance owns.** Two allied "take" armies both score, because each army scores its own primary.
- **Secondary dealing:**
  - Candidates are built in a fixed order: pool order, then sorted params.
    - Sites: by id, excluding sites the side itself owns.
    - Types: the exact type ids of living hostile units.
    - Tags: the def's candidate tags that some living hostile unit has.
  - A side never holds two identical missions (same def and params).
  - Each deal draws `state.random.roll(0, n - 1)`. With no candidates, the hand stays short and is retried at the next round end.
- **Impossible missions are discarded and replaced at round end:** no living hostile of that type or tag is left. A side's secret target being gone is not a reason to fail the battle.
- **VP cap tie:** if two alliances are at or above the cap and tie for the highest total, the battle goes on (as the doc proposed).
- **Round limit:** checked when round N ends, after that round's scoring.
- **End-of-round order:**
  1. `round_ended`;
  2. round-end steps (primary site scoring, then discarding and refilling impossible secondaries);
  3. victory check;
  4. next round.

  Scoring happens before the cap and limit checks.
- **A pre-existing quirk:** `round_ended` *triggers* reach the dispatcher only after the next round's events. Scoring therefore uses a sequencer step, not a `round_ended` listener. This is raised below, not fixed.
- Sites live in the **scenario** (`BattleScenarioDef.objectives`), not the map: a map is terrain only and can be reused with other objectives.

## Global Constraints
- Run commands from the repo root. `$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"`.
- Run `& $g --headless --path godot_files --import` after adding or renaming any `class_name`.
- Full suite: `& $g --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`.
  - Report the count; there must be no "leaked" lines.
  - Run new test files alone with `-gselect` too.
  - The `--headless --verbose --quit-after 120` boot must be clean.
- **Leak traps (CLAUDE.md):**
  - in subclasses, static constructors and `from_dict` use bare `new()`;
  - never name a script's own `class_name` in its instance methods;
  - in Node scripts, use untyped `Array`s for sim objects;
  - keep the script graph acyclic. `ObjectiveDef` bases take `RefCounted` state and context params and cast in the leaves, like the `AbilityDef` blocks.
- Every new event is registered in `BattleEventCodec` (`test_codecs.gd` enforces it). There is no abstract `class_name` under `BattleEvent`.
- **Determinism:**
  - iterate sides ascending, sites by id (`String` sort for `StringName`), missions by id;
  - all dealing goes through `state.random`; ints only.
- Expected failures are returned values (`SimResult`, validation `PackedStringArray`), never `push_error`.
- **No commits** (the user commits). Use `git mv` / `git rm` only for moves and deletions. Leave `docs/factions/` alone. Docs first (Task 0); CLAUDE.md in the last task.

## Review Focus
1. **Capture semantics** (Task 4):
   - the end of a move captures; passing through doesn't;
   - revive and battle start capture;
   - recapture by an enemy; an ally's transfer;
   - a 2×2 unit whose footprint covers the tile;
   - no event when the owner doesn't change.
2. **Kill credit** (Task 5):
   - a commander's skill kill counts for its side;
   - an ally's kill doesn't;
   - a friendly-fire or no-killer death scores nothing;
   - a victim that is hostile to the side is required.
3. **A VP-cap win mid-turn** (Task 7): a kill that crosses the cap ends the battle in the same `submit`, `battle_ended` has reason `vp_cap`, and nothing runs after it.
4. **Determinism** (Task 8): the same seed gives the same hands. An order log replayed twice gives the same events, VP and outcome. Existing RNG golden values are unchanged for scenarios without secondaries (no extra draws).
5. **Hidden coupling:**
   - `VictoryCondition`s and the HUD read VP only through `BattleObjectives` / `ObjectiveService` queries;
   - nothing outside `ObjectiveService` changes `state.objectives`.

---

### Task 0: Design docs (spec first)
**Files:**
- `docs/design/objectives-and-victory.md` (main rewrite);
- `combat-map.md`, `conditions-and-events.md`, `turn-order-and-actions.md`, `combat-overview.md`, `tags.md`, `README.md`.

- [ ] **Step 1: objectives-and-victory.md.**
  - Status line.
  - §1: endings table: cap and limit implemented, the tie rules settled, 0 = off.
  - §2: VP per side; the alliance total is the sum and is what's shown and compared; VP are only gained.
  - §3: objectives:
    - primary per army (scenario-assigned now, player-chosen later);
    - secondaries: a hand of 2, the dealing and discard rules above;
    - the kill-credit rule;
    - the exact-type exception.
  - §3.1: rewrite points of interest as **objective sites**:
    - one tile, sticky capture on entering (end of move, revive, battle start);
    - no contest possible;
    - the old "control radius" and "contested" text moves to *Future*.
  - §3.2: list the five shipped objective kinds and the demo numbers table.
  - Resolve the §6 open question on the VP-cap tie.
- [ ] **Step 2: Other docs.**
  - combat-map.md: sites are scenario data drawn on tiles.
  - conditions-and-events.md: new events `site_captured`, `victory_points_scored`, `mission_dealt`, `mission_completed`, `mission_discarded`; rename the planned `objective_control_changed` to `site_captured`.
  - turn-order-and-actions.md: the end-of-round order above.
  - combat-overview.md: the flow lines.
  - tags.md: the exact-type exception.
  - README.md: statuses.

### Task 1: Flow hooks and lookups
**Files:**
- Create: `sim/turns/battle_start_step.gd` (`BattleStartStep`), `sim/turns/round_end_step.gd` (`RoundEndStep`).
- Modify: `sim/turns/turn_sequencer.gd`, `sim/turns/turn_state.gd`, `sim/battle/side_relations.gd`, `sim/battle/battle_state.gd`.
- Tests: `tests/sim/turns/test_turn_sequencer.gd`, `tests/sim/battle/test_side_relations.gd`, `test_battle_state.gd`.

**Produces:**
- `BattleStartStep.run(state) -> Array[BattleEvent]` and `RoundEndStep.run(state) -> Array[BattleEvent]`: abstract, with `push_error` if not overridden.
- `TurnSequencer`:
  - `register_battle_start_step` and `register_round_end_step`;
  - `start_battle` order: `battle_started`, start steps, `_decide`, round 1;
  - `_advance`: `round_ended`, `turns.round_over = true`, round-end steps, `_decide`, next round.
- `TurnState.round_over` is reset by `start_round`.
- `SideRelations`:
  - `alliance_sides(side) -> PackedInt32Array`: sorted, includes the side itself;
  - `alliances() -> Array[PackedInt32Array]`: every alliance, singletons included, ordered by their smallest side.
- `BattleState.side_of(actor_id) -> int`: living unit, corpse or commander; `0` if unknown.

- [ ] **Step 1: Failing tests:**
  - a recording start step runs once before round 1;
  - a round-end step runs after `round_ended` and before `round_started`;
  - `round_over` is true while the round-end steps run;
  - the alliance helpers, with the demo's 1+2 vs 3;
  - `side_of` for a corpse and a commander.
- [ ] **Step 2:** Run; expect FAIL. **Step 3:** Implement and run `--import`. **Step 4:** Full suite green; existing flow events are unchanged when no steps are registered.

### Task 2: Objective data model and validation
**Files:**
- Create in `sim/objectives/`:
  - `objective_site.gd` (`ObjectiveSite`: `id`, `display_name`, `cell`);
  - `primary_assignment.gd` (`side`, `objective: ObjectiveDef`);
  - `objective_setup.gd` (`ObjectiveSetup`: `sites`, `primaries`, `secondary_pool: Array[ObjectiveDef]`, `hand_size := 2`, `vp_cap := 0`, `round_limit := 0`);
  - `objective_def.gd` (abstract `ObjectiveDef`: `id`, `display_name`, `category {PRIMARY, SECONDARY}`, `vp`);
  - `hold_sites_objective.gd`, `destroy_units_objective.gd`, `take_site_objective.gd`, `destroy_unit_type_objective.gd`, `destroy_tagged_objective.gd` (`candidate_tags: Array[StringName]`).
- Modify:
  - `sim/data/battle_scenario_def.gd` (`objectives: ObjectiveSetup`, nullable = no VP play);
  - `sim/battle/battle_factory.gd` (validation);
  - `tests/helpers/battle_builder.gd`: `.site(id, cell)`, `.primary(side, def)`, `.secondaries(pool, hand_size)`, `.vp_cap(n)`, `.round_limit(n)`.
- Test: `tests/sim/objectives/test_objective_setup.gd`.

**Produces:**
- `ObjectiveDef.validate(rules: RulesData) -> PackedStringArray`:
  - a tag must exist in `rules.tags`;
  - the category must suit the slot: primaries need PRIMARY, the pool needs SECONDARY;
  - `vp >= 1`.
- Abstract evaluator methods, to be filled in Tasks 4–6. The params are `RefCounted` (leak trap):
  - `reacts_to() -> Array[StringName]`;
  - `on_event(ctx, mission, event) -> int` (VP, 0 = none);
  - `on_round_end(ctx, mission) -> int`;
  - `candidates(ctx, side) -> Array[Dictionary]` (secondaries);
  - `is_possible(ctx, mission) -> bool`;
  - `describe(mission, state) -> String`.
- `ObjectiveSetup.validate(map, rules, sides)`, called by `BattleFactory`. It requires:
  - unique site ids and cells;
  - site cells in bounds and passable;
  - at most one primary per side, and only for existing sides;
  - `hand_size` in 0..5;
  - cap and limit ≥ 0.

- [ ] **Step 1: Failing tests:**
  - a valid setup builds;
  - a duplicate site id, a site on water, two primaries for one side, a secondary def used as a primary, and an unknown tag in `candidate_tags` each give a specific error;
  - a scenario without objectives is unchanged.
- [ ] **Steps 2–4:** FAIL, then implement, `--import`, full suite green.

### Task 3: Battle objective state
**Files:**
- Create: `sim/objectives/battle_objectives.gd` (`BattleObjectives`), `sim/objectives/mission.gd` (`Mission`), `sim/objectives/site_state.gd`.
- Modify: `battle_state.gd` (`var objectives: BattleObjectives`, empty by default), `battle_factory.gd` (build it from the setup).
- Test: `tests/sim/objectives/test_battle_objectives.gd`.

**Produces:**
- `Mission`: `id: int`, `def_id`, `side`, `params: Dictionary` (JSON-safe), `to_dict` / `from_dict`.
- `BattleObjectives`:
  - `setup` (the `ObjectiveSetup` Resource);
  - `site(id)`, `sorted_sites()`, `site_at(cell)`;
  - `owner_side(site_id)`, `set_owner`;
  - `primary(side) -> Mission`;
  - `hand(side) -> Array[Mission]`, `add_to_hand`, `remove_from_hand`, `next_mission_id()`;
  - `def(def_id)`, from the setup's primaries and pool;
  - `side_vp(side)`, `add_vp(side, n)`;
  - `alliance_vp(relations, side)`, `alliance_totals(relations) -> Array` of `{sides, vp}`;
  - `has_vp_play()`;
  - `to_dict()` (versioned) / `from_dict(d, setup)`.
- The mutators are documented as "`ObjectiveService` only".

- [ ] **Step 1: Failing tests:**
  - the factory makes one primary `Mission` per assigned side, with ids ascending by side;
  - sites start unowned;
  - VP add up per side and per alliance;
  - JSON round trip (`JSON.stringify` / `parse`) gives the same data.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 4: Site capture
**Files:**
- Create:
  - `sim/objectives/objective_service.gd` (`ObjectiveService`, capture part);
  - `sim/objectives/objective_context.gd`;
  - `sim/objectives/objective_trigger_provider.gd` (`ObjectiveTriggerProvider`);
  - `sim/objectives/objective_start_step.gd`;
  - `sim/events/site_captured_event.gd` (`site_captured`: `site_id`, `side`, `previous_side`, `unit_id`).
- Modify: `battle_services.gd` (`objectives: ObjectiveService`; register the provider and the start step), `battle_event_codec.gd`.
- Test: `tests/sim/objectives/test_site_capture.gd`.

**Produces:**
- `ObjectiveService.capture_under(state, unit) -> Array[BattleEvent]`: every site whose tile is in the unit's `Footprint.cells`, where `owner != unit.side`.
- `ObjectiveTriggerProvider`:
  - global listeners, owner `NO_OWNER` (they run last);
  - a capture listener on `unit_moved` (the final anchor's footprint) and `unit_revived`;
  - in Task 5, a mission listener for every event type some active mission `reacts_to()`.
- `ObjectiveStartStep` captures the sites under starting units, by ascending unit id. Task 6 adds dealing to it.

- [ ] **Step 1: Failing tests (Review Focus 1)**, all through `services.engine.submit`.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 5: VP scoring and the two primaries
**Files:**
- Modify: `objective_service.gd`, `hold_sites_objective.gd`, `destroy_units_objective.gd`, the provider.
- Create: `sim/objectives/objective_round_end_step.gd`, `sim/events/victory_points_scored_event.gd` (`victory_points_scored`: `side`, `amount`, `objective_id`, `mission_id`, `side_total`, `alliance_total`).
- Test: `tests/sim/objectives/test_primary_objectives.gd`.

**Produces:**
- `ObjectiveService.score(state, mission, amount) -> Array[BattleEvent]` is the only path that adds VP.
- `DestroyUnitsObjective.on_event(unit_died)`:
  - the victim is a corpse hostile to the mission's side;
  - `state.side_of(killer_id) == side`.

  Then it scores `vp`.
- `HoldSitesObjective.on_round_end`: `vp × (sites owned by sides friendly to or equal to the mission's side)`.
- `ObjectiveRoundEndStep` runs primaries in ascending side order. Task 6 adds the secondary upkeep.

- [ ] **Step 1: Failing tests:**
  - Review Focus 2;
  - round-end site VP for one site and for two allied "take" armies;
  - VP events appear between `round_ended` and `round_started`;
  - a "destroy" side earns no site VP.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 6: Secondary missions
**Files:**
- Modify: `take_site_objective.gd`, `destroy_unit_type_objective.gd`, `destroy_tagged_objective.gd`, `objective_service.gd`, the start step and the round-end step.
- Create the events `mission_dealt` (`side`, `mission` as a dict), `mission_completed` (`side`, `mission_id`) and `mission_discarded` (`side`, `mission_id`). Register them in the codec.
- Test: `tests/sim/objectives/test_secondary_missions.gd`.

**Produces:**
- `ObjectiveService.deal(state, side)` fills the hand up to `hand_size` using the candidate rules above.
- A completion on a secondary does, in order:
  1. score;
  2. `mission_completed`;
  3. remove it from the hand;
  4. deal a replacement.
- Secondary completions:
  - `TakeSiteObjective`: `site_captured` with `site_id == params.site` and `side == mission.side`.
  - `DestroyUnitTypeObjective`: `unit_died`, victim `type.id == params.unit_type` (exact), hostile, killed by its own side.
  - `DestroyTaggedObjective`: the same, with the victim `has_tag(params.tag)`.
- The round-end step discards impossible missions (`mission_discarded`), then refills every hand in ascending side order.

- [ ] **Step 1: Failing tests:**
  - with seed 1 the hands are an exact pinned list;
  - the same seed gives the same hands; another seed gives different ones;
  - no duplicates in a hand;
  - an owned site is not dealt to its owner;
  - completing a secondary scores, refills, and the new mission differs from the hand;
  - "destroy a trooper" is not met by a `veteran_trooper`;
  - a type whose last unit an ally killed is discarded at round end and replaced;
  - a scenario without a pool makes zero RNG draws.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 7: VP endings
**Files:**
- Create: `sim/victory/victory_point_cap.gd`, `sim/victory/round_limit.gd`.
- Modify: `battle_outcome.gd` (`REASON_VP_CAP`, `REASON_ROUND_LIMIT`), `battle_services.gd` (register them after `LastAllianceStanding`).
- Test: `tests/sim/victory/test_vp_victory.gd`.

**Produces:**
- `VictoryPointCap`: off when the cap is 0. The single highest alliance at or above the cap wins; a tie at the top plays on.
- `RoundLimit`: off when the limit is 0. When `turns.round_over` and `round_number >= limit`: the highest alliance total wins; a tie is a draw (empty `winner_sides`).
- `winner_sides` = all of the alliance's sides.

- [ ] **Step 1: Failing tests:**
  - Review Focus 3;
  - the cap is reached by round-end site scoring;
  - the cap tie plays on;
  - the limit win and the limit draw;
  - both off means existing behaviour;
  - last alliance standing still wins first.
- [ ] **Steps 2–4:** FAIL, implement, green.

### Task 8: Shipped data, demo and determinism
**Files:**
- Create: `data/objectives/{take_sites,destroy_enemy,secure_site,hunt_type,hunt_tag}.tres`.
- Modify:
  - `tools/generate_demo_content.gd`: the `SITES` const `[id, name, cell]`, the primaries, the pool, cap 60, limit 8. Keep `combat-map.md` §14 in sync.
  - Regenerate `data/scenarios/demo_sandbox.tres` with the tool. Don't hand-edit it.
  - `tests/sim/data/test_data_integrity.gd`: every objective file validates.
  - `tests/sim/turns/test_turn_determinism.gd`: a new test.
- [ ] **Step 1: Failing tests:**
  - the demo scenario builds with 3 sites, 3 primaries and 2 secondaries per side;
  - Review Focus 4: a replay log with moves onto sites, kills and a round end, run twice, gives equal events, VP, hands and outcome;
  - the existing golden values are untouched.
- [ ] **Steps 2–3:** Create the data, regenerate, run `--import`, then the full suite green.

### Task 9: Sandbox client
**Files:**
- Create: `client/battle/sites_view.gd`: a marker per site, a flag or ring coloured by `SidePalette` for the owner and neutral grey when unowned.
- Modify:
  - `sandbox_hud.gd`:
    - a VP panel listing alliance totals;
    - tapping it toggles the per-side breakdown (a Button, ≥ 52 px; no hover);
    - a missions list for the active actor's side: its primary plus hand cards, from `ObjectiveDef.describe`;
    - all of it is public info.
  - `describe_outcome` adds the reason and the final alliance VP.
  - `units_view.gd` or `battle_sandbox.gd` wiring: register animations for `site_captured` (recolour the marker), `victory_points_scored` (refresh the HUD and show a floating "+N VP") and the `mission_*` events (refresh the cards).
  - Don't edit `.tscn` files; build the UI in code like `_order_list`.
- Test: `tests/client/test_sandbox_objectives.gd`.

- [ ] **Step 1: Failing tests:**
  - the demo shows 3 markers;
  - moving a unit onto a site recolours its marker;
  - the VP panel text after a kill;
  - the breakdown toggle shows the per-side lines;
  - the mission cards list the primary and 2 secondaries;
  - `describe_outcome` for `vp_cap`, `round_limit` and a draw.
- [ ] **Steps 2–4:** FAIL, implement, then the suite and boot clean.

### Task 10: CLAUDE.md and final verification
- [ ] **Step 1: CLAUDE.md.** Add an **Objectives and VP** bullet:
  - `ObjectiveSetup` lives in the scenario;
  - `state.objectives` (`BattleObjectives`, data only);
  - `ObjectiveService` is the only mutator;
  - `ObjectiveTriggerProvider` for event reactions;
  - `BattleStartStep` / `RoundEndStep` hooks;
  - `VictoryPointCap` / `RoundLimit`;
  - "new objective kinds are one `ObjectiveDef` subclass; content is `.tres`";
  - the exact-type exception next to the Tags rule;
  - the new events are registered in the codec.
- [ ] **Step 2: Final verification:**
  - `--import`, then the full suite green with the count, no leaks;
  - every new test file clean alone;
  - the verbose boot is clean;
  - manual sandbox run: a unit ends its move on site B and the marker changes; a kill shows "+10 VP"; the round end scores sites; the hands refill; the VP cap ends the battle with its reason.

## Raised issues (not in M8)
- The player chooses the primary before the battle (army setup screen / adventure map).
- `round_ended` triggers reach the dispatcher only after the next round started. Before triggers rely on round ends, fold the round-end events through the queue before `_start_round`.
- Retreat (§4), multi-tile areas, control radius, site requirements and site effects on holders.
- A round-limit tiebreaker (army value) instead of a draw.
- Battle-result reporting to the adventure map (§5) with VP per side.

## Execution: subagents or native

**Recommendation: subagent-driven, as in M6/M7, with docs done natively.**
- **Why subagents:**
  - 11 sequential TDD tasks, each with leak checks and single-file runs, would fill this already compacted main context several times over.
  - Fresh implementers keep each task's context small.
  - The spec and code reviews caught real defects in M7: placement coupling, full-HP resurrect, client rule duplication.
  - The interfaces between tasks are explicit (the "Produces" blocks), which is what subagent hand-offs need.
- **Why not fully native:** it's cheaper per task. But this conversation's context would compact mid-milestone and lose rulings, and nobody would review independently.
- **Hybrid tweaks to cut cost:**
  - Do Task 0 (docs) and Task 10 (CLAUDE.md and verification) natively; they need the Q&A context.
  - Tasks 1–9 by subagents: sonnet for the data, events and client tasks (2, 3, 8, 9); opus for the structural ones (1, 4, 5, 6, 7).
  - Use one combined spec and quality review per task instead of two passes. Keep the final whole-milestone review.
  - Keep the M7 tree-snapshot helpers (`snap.sh` / `pkg.sh`) and the "no commits" rule.
