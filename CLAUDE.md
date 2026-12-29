# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Metawars: a turn-based strategy game mixing a HOMM3-style adventure map with WH40k-style tactical battles.
Low-poly 3D, Godot 4.7, GDScript, GPL-3.0. Targets **Windows and Android from day one**, with cross-platform
**asynchronous multiplayer** through an authoritative server.

Status: early stage. The tactical battle sim is built (grid, terrain, units and commanders, movement, attacks,
damage, turns, triggers, abilities, objectives and victory points, random battle maps, animated 3D unit models)
with a playable sandbox and a zoom/pan camera, and a deployment phase (turn 0) on maps with deploy zones
(`client/battle/battle_sandbox.tscn`, the main scene's first stop; it can also generate a battle on a random map).
Adventure maps can be generated from templates, saved, opened and looked at as they will look in the game (textured
terrain, objects at their real size as placeholder blocks, a zoom from close up to a strategic view;
`client/adventure/map_preview.tscn`, the sandbox's debug button *World map*). From there *Play* starts a **match for several
players on one device** (`client/adventure/match/match_screen.tscn`): heroes walk, take pickups, claim sites, get income, meet
guards (armies of real units, beaten automatically), trade at markets, hire at mercenary camps, choose what a chest gives and learn talents;
days, clashes and the vote work. Not built: battles from the map (hired units only stand in the army), towns, upkeep, fog, saving,
AI. Server and multiplayer below are the **target design**; create
missing directories following it. No export presets yet.

**Game rules and specs live in `docs/combat design/` (battles) and `docs/strategic design/` (adventure map,
economy, heroes; mostly Draft)**, one doc per feature; start with each folder's README. Read the relevant doc
before changing rules, and update it in the same change as the code and tests.

## Game structure

Two layers, as in HOMM3:

- **Adventure map**: heroes/armies, towns, resources, exploration. Orders act **at once**, on the player's own copy of the
  day. Turns are **simultaneous** until players clash (used the same thing, or their armies met): finished turns are compared,
  the players in a clash are rewound and play the day again **one after another**, everybody else's day stays; all players must
  vote to get simultaneous turns back. The result must never depend on *who finished first*: check every pair, apply in player
  order, break ties by stable IDs. Spec: `docs/strategic design/map-turns-and-orders.md`.
- **Tactical battle**: a separate battle screen on a **square grid**. Battles can have **N sides** (free-for-all
  or alliances), so never assume two sides: model sides as a collection and relations between them explicitly.
  Units act in **initiative order across all sides** (HOMM3-style). Each activation is submitted asynchronously,
  and the server then notifies the owner of the next unit.
- **A turn waits for its battles**: a battle starts in the middle of a player's map turn, and the turn goes on when it is
  over. (Not connected yet: guards are beaten automatically.)

## Architecture

The core rule: **game rules live in a deterministic simulation that knows nothing about Nodes, scenes, rendering,
input, or networking.** The same simulation code runs in the client (prediction and UI previews), on the headless
server (the authority), in AI players, and in replays.

Target layout under `godot_files/`:

- `sim/`: pure rules. Game state, the map and battle models, order validation and resolution. Classes extend
  `RefCounted`/`Resource`, never `Node`. The main entry points have the shape
  `validate(state, player, order)` and `resolve(state, orders) -> events`.
- `shared/`: things both client and server need: the order/event serialization and protocol message definitions.
- `client/`: presentation. Scenes, 3D views, camera, UI, input. It reads sim state, plays back the events it
  receives as animations, and turns player input into orders. It never changes game state directly.
- `server/`: the headless Godot entry point. HTTP/WebSocket API, accounts and game lobbies, turn deadlines,
  notifications, and database persistence. It runs sim resolution and is the only authority.
- `ai/`: AI players. They read sim state and emit the **same order objects** a human would submit. AI runs on
  the server and takes its activations or map orders as soon as it is its turn.
- `assets/`: models (`.glb`), textures, audio. Unit models: `assets/units/<faction>/<family>/<id>.glb`
  (+ the extracted texture), imported through the unit pipeline (see Assets). `assets/world/`: the adventure map's
  ground textures and props, made by the scripts in `raw_assets/world/`. `assets/ui/icons/`: icons (`raw_assets/ui/`).
- `data/`: rules data as `.tres` Resources (terrain types, unit types, maps, scenarios). The definition classes
  live in `sim/data/`. Visual mappings (colours, models) live in `client/`, keyed by the data's `id`.
  Units are nested by **faction and family**: `data/units/<faction>/<family>/<id>.tres` (a family = a base unit
  and its upgrades via `parent`; folders `f<N>_<faction>/t<tier>_<base id>`;
  units-and-stats.md §4.3). **A new unit also needs a power and a price** in `data/units/unit_power.json` and `unit_prices.json` (run
  `tools/unit_power.gd`, it fills in both), or the world map's rules don't load. Client visuals and models mirror that tree. **`ContentIndex`** (`sim/data/`) is the
  one scan for nested content (units, unit visuals, unit models) (`files(root, ext)`, `paths_by_stem(root)`; export-safe via
  `ResourceLoader.list_directory`): look content up by id, never hard-code `res://data/units/<id>.tres`.
  Adventure-map content is flat: `data/adventure/{terrain,resources,objects,themes,contents,heroes,talents}/<id>.tres`, the generator's
  numbers in `worldgen_tuning.tres`, what players start with in `match_start.tres`, levels in `hero_growth.tres`, and map templates as JSON in
  `templates/<id>.json`.
- `tools/`: headless authoring scripts (`extends SceneTree`), e.g. `generate_demo_content.gd`, which
  regenerates the demo map and scenario from ASCII. `tools/import/` holds the unit-model import
  (`meshy_unit_import.gd`, a thin `EditorScenePostImport` over the testable `MeshyImportRules`).
- `tests/`: GUT tests mirroring `sim/` and `client/` paths. `tests/helpers/battle_builder.gd` (`BattleBuilder`)
  builds battle states from ASCII maps; use it instead of hand-assembling states. `TestContent.unit_def(id)`
  loads shipped units by id, `unit_of_size(n)` gives one of any footprint; `FakeModel.build(clips)` makes a stand-in animated model, `FakeFigure` /
  `FakeFigureFactory` record what figures were asked to play. Exclude `tests/` and `tools/` from exports.

### Battle sim: how it fits together

- `BattleScenarioDef` (data) → `BattleFactory.from_scenario(scenario, rules, seed)` → `BattleState`: grid,
  units, occupancy, side relations, rules and the battle's `BattleRandom`.
- `BattleServices.create_default()` wires the stateless services: `MovementRulesFactory`, `Pathfinder`,
  `BattleOrderProcessor`, `StatChangeService`, `DamageService`, `VictoryRules`, `TurnSequencer`, `BattleEngine`.
  Composition roots (scenes, tests, later the server) use it.
- **Turns** (`sim/turns/`, spec in `docs/combat design/turn-order-and-actions.md`):
  - **Submit orders through `BattleEngine`** (`services.engine.start_battle(state)` once, then
    `services.engine.submit(state, order)`). It checks that the battle is running and the order's
    `actor_id()` is the active actor (unit or commander), runs the handler, checks and pays the turn cost,
    then settles the flow:
    `TurnSequencer.after_action` (victory checks, end of turn) is repeated, its events going through the
    trigger queue, until it returns `[]`. **A departed active actor ends its turn** (a dead unit, or a commander
    whose side was wiped; any cause, including `turn_started` triggers). `BattleOrderProcessor` is the
    dispatcher behind it (handler unit tests use it
    directly).
  - **Multi-stage orders** (move-then-attack = `AttackOrder` with a `path`) are one order: the handler
    validates the whole order up front and splits it with `BattleOrderHandler.stages()`. The processor owns
    the one stage loop: later stages are re-validated after the earlier stages' triggers, and a stage that
    became illegal yields `order_interrupted` (the full cost is still paid). After each stage the engine's
    callback runs the triggers, then `TurnSequencer.check_victory`; once `state.is_over()` the loop stops
    (`battle_ended` is the last event; the cost is still paid). Handlers' `apply` only sees single-stage orders.
  - Each handler declares what an order uses up with `turn_cost()` (`TurnCost`: move / action / ends turn).
    The attack's flags come from `AttackProfile` (`BasicAttack`).
  - `TurnState` (`state.turns`) is the only turn bookkeeping; `TurnSequencer` is the only code that advances
    rounds and turns. `TurnOrder` sorts `TurnEntry`s (speed, rotated side order, commander first, id;
    `TurnEntry.is_commander`).
  - New start-of-turn behaviour (effect durations, cooldowns, triggers) is a `TurnStartStep`
    (`run(state, actor: BattleActor)`) registered on the sequencer. Once-per-battle setup is a `BattleStartStep`
    (after `battle_started`, before round 1) and end-of-round work a `RoundEndStep` (after `round_ended`, with
    `turns.round_over` true, before the victory check). New ways to end a battle are `VictoryCondition`s
    registered on `VictoryRules`.
    `state.outcome` is set once the battle is decided.
- **Dead stacks are corpses.** `DamageService` moves a wiped-out unit to `state.corpse(id)` and off the
  occupancy map; `state.unit()`, `sorted_units()` and occupancy see living units only, so readers never filter.
- **Movement legality is defined once.** It's a `MovementRuleSet` made of small `MovementRule` classes
  (`sim/movement/rules/`), chosen per unit by `MovementRulesFactory` from its `movement_mode` and tags.
  `Pathfinder` (which proposes paths) and `MoveOrderHandler` (which validates them authoritatively) both use it.
  Add rules or modes with `register_rule` / `register_mode`; don't add special cases to existing rules.
  The future zone-of-control rule hooks into `MovementRule.ends_movement`.
  `Pathfinder.search(state, unit, sources, budget := UNLIMITED)` is the multi-source search (`reachable` delegates
  to it). The rules are on a hot path: use **one `MoveContext` per search or validation on a state that doesn't
  change meanwhile** (`NoCornerCuttingRule` memoises per context; the 1x1 entered-cells array is reused).
- Orders carry the **full path**. The server validates it step by step rather than re-running pathfinding.
  New order types get a `BattleOrderHandler` registered on the processor.
- Applying an order returns `BattleEvent`s, and the client animates only from those. Orders and events
  serialize with `to_dict()`/`from_dict()` (versioned, JSON-safe, via `SimCodec`). Decode them generically
  with `BattleEventCodec.create_default()` / `BattleOrderCodec.create_default()` (`SimTypeCodec`).
  **Every new event or order type must be registered there**; `test_codecs.gd` finds every
  `BattleEvent` / `BattleOrder` subclass and fails if one is missing.
- **Stats** (`sim/stats/`, spec in `docs/combat design/units-and-stats.md`):
  - `StatCatalog` (`data/stats/stat_catalog.tres`) defines every stat and pool. `RulesData` wraps the
    `StatRegistry` and the compiled `unit_types` and `commander_types`. Create it once in a composition root
    (`RulesData.load_default()`)
    and pass it in; there are no autoloads.
  - Commanders have their own catalog (`data/stats/commander_stat_catalog.tres`, `RulesData.commander_stats`,
    ids in `CommanderStatIds`; pool `tactics_points`). Units and commanders use **different catalogs**, so
    stat indices differ: resolve ids through the holder's own registry (`actor.stats.registry()`), never a
    shared one. `StatCatalog.validate(required_stats, required_pools)` takes each catalog's required ids.
  - Refer to stats in code only through `StatIds` constants. Stats that only data refers to need no constant,
    but every `StatIds.REQUIRED` stat must exist in the catalog.
  - **Change unit stats only through `StatChangeService`** (`BattleServices.stat_changes`): it applies
    consequences (max HP → `StackHealth` shift, pool max → clamp) and returns events. Never call
    `StatBlock.add_modifier` from game code. Base values never change in battle; permanent changes are
    modifiers with their own `source`. The one exception is actor construction: `ActorParts.build` (units
    and commanders) installs the type's passive abilities (`PassiveAbilities`, source `ability:<id>`) before
    HP and pools are built.
  - `StatChangeService` is still typed to `BattleUnit`: commander stat changes need it generalised first.
    (`DamageRequest` already takes any `BattleActor` source.)
  - `StatCalculator` is the only implementation of the modifier formula, including the stack-scaled
    damage variant.
  - New consequences of a stat change: `StatChangeService.register_handler` (keyed by stat id).
  - A battle carries its rules (`BattleState.rules`). Resolve stat ids for a battle through
    `state.rules.stats` (units) or `actor.stats.registry()`, never through a separately loaded registry:
    stat indices differ between catalogs.
- **Combat** (`sim/combat/`, spec in `docs/combat design/attacks-and-damage.md`):
  - **Remove HP only through `DamageService.deal`** (`BattleServices.damage`). It rolls the crit, applies
    the result, handles death and returns `damage_dealt` / `unit_health_changed` / `unit_died` events.
    Future abilities, triggers and area damage build a `DamageRequest` and call it. A target that isn't a
    living unit of the battle (a corpse) gets nothing and no events, so a stack dies once.
  - `DamageCalculator` is the pure pipeline (no RNG, no mutation): resolution, the client preview
    (`DamageCalculator.preview`) and AI all use it. `DEFENCE_K` lives there. The minimum-1 rule runs before
    the damage hooks, so hooks can bring damage to exactly 0.
  - Position-dependent damage (cover, flanking; future) reads `DamageRequest.source_anchor` (the planned
    anchor in a move-then-attack preview), never `source.anchor`.
  - **Attack legality is defined once**, in `AttackTargeting.check` (hostile, range, line of sight; it can also
    check from a hypothetical anchor). The order handler, client highlights, `AttackPlanner` (move-then-attack)
    and AI use it. The basic attack's definition is `BasicAttack.profile_for` → `AttackProfile`.
  - Distance between units: `Footprint.distance` (built on `GridMath.distance`).
- **Line of sight** (`sim/sight/`, spec in `docs/combat design/attacks-and-damage.md` §3): binary, grid math only, never
  physics. **`sim/sight/` is the only line-of-sight code**: never copy the trace or the per-cell rule.
  - `LineOfSight.can_see(state, viewer, viewer_anchor, target)` is the one entry (attacks, unit-targeted abilities):
    exemption tags (`SightTags`: `ignores_line_of_sight`, `always_visible`; [Towering] / [Artillery] grant them),
    then `Concealment` (whole footprint on `conceals` terrain), then `SightLine.is_clear` from any viewer cell to
    any target cell.
  - `SightLine` (`is_clear`, `step_blocked`) is the supercover trace + corner rule; what blocks is a
    `SightBlockers` strategy: `TerrainSightBlockers` (terrain only: the line shape, map metrics) or
    `BattleSightBlockers.for_viewer` (terrain + units). New blocking behaviour is a tag or a `SightBlockers`
    subclass.
  - Terrain: `TerrainDef.sight` (`CLEAR` / `BLOCKS` / `CONCEALS`; `BattleGrid.blocks_sight` / `conceals`).
    Only units hostile to the viewer block (`SightBlocking`), unless tagged `blocks_sight` / `never_blocks_sight`.
    There are no heights; how tall a wall looks is `TerrainPalette.heights` in the client.
- **Tags** (`sim/tags/`, spec in `docs/combat design/tags.md`): every tag is defined in
  `data/tags/tag_catalog.tres` (`TagDef`, with `grants`). Units, abilities and conditions may only use defined
  tags (the compiler and `test_data_integrity.gd` check). Rules ask `has_tag()` or a `TagQuery` on any tag
  carrier (`BattleUnit` answers from its effective set: type tags expanded through `grants` plus runtime
  grants), never a unit-type id. `RulesData.tags` is the `TagRegistry`. The one exception: an objective may
  name an exact unit type as content identity (`DestroyUnitTypeObjective`, objectives-and-victory.md §3.3).
- **Conditions** (`sim/conditions/`): `Condition` Resources are data and evaluator at once (stateless, never
  change state), evaluated against a `ConditionContext` (roles self, source, target, ability, event + state).
  Stat modifiers (`StatModifierDef.condition`), triggers and damage hooks all use them.
- **Abilities** (`sim/abilities/`, `data/abilities/<id>.tres`, `AbilityDef`, spec in
  `docs/combat design/abilities.md`): passives (modifiers + granted tags) and active abilities. Unit types list
  them (`abilities` / `abilities_removed`, inherited like tags).
  - An active ability is **data built from block Resources** (stateless, data and evaluator at once, like
    `Condition`): targeting (`UnitTargeting` / `CellTargeting` + `TargetFilter` + `AreaShape`: single,
    square, line), costs (`PoolCost` OWN/SIDE, `CooldownCost`; `check` / `pay` take the ability id) and
    operations (`DealDamageOperation` with `FormulaDamage` / `AttackDamage`, `ResurrectOperation`,
    `GrantExtraTurnOperation`) with `AmountFormula` / `AmountTerm` for amounts. **New abilities are data;
    a new block kind is one class.**
  - `AbilityService` (`BattleServices.abilities`) is the one find / validate / turn_cost / resolve / preview
    path, used by `UseAbilityHandler` and by client previews (`AbilityPreview`). Validation is atomic: all
    costs are checked before any is paid. The order is `UseAbilityOrder` with an `AbilityTarget`
    (`unit(id)` or `at_cell(cell)`).
  - `actions_per_turn` is a stat in both catalogs; `TurnState` counts `actions_used` against
    `actions_allowed`.
  - `ActorAbilityState` (`BattleActor.abilities_state`) holds cooldowns; `AbilityCooldownStep` (a
    `TurnStartStep`) ticks them (cooldown N = unusable on the owner's next N turns).
  - Extra turns: `TurnState.grant_extra_turn` (FIFO, runs right after the current turn). Revive:
    `BattleState.return_anchor` / `revive_unit` plus `turns.drop_pending`, so the stack acts next round.
  - `DamageRequest` takes any `BattleActor` source and a `flat_amount` (`from_formula`); non-flat damage
    needs a unit source.
  - Events: `ability_used`, `extra_turn_granted`, `unit_revived` (registered in `BattleEventCodec`).
- **Triggers and damage hooks** (`sim/triggers/`, conditions-and-events.md §4):
  - Events from orders and the turn flow go through `TriggerDispatcher` (inside `BattleEngine`): FIFO queue,
    listeners ordered by owner (acting actor, turn order, global last) then registration, chain limit 8
    (`trigger_skipped`). Only the dispatcher sets the event envelope `cause` / `depth`.
  - Before phase: `DamageHook`s run inside the damage pipeline and must be **pure** (edit only the
    `PendingDamage`), so `DamageService.preview` includes them. Side effects are after-phase
    `TriggerListener`s whose `TriggerAction` uses `TriggerServices` (e.g. `damage.deal`).
  - **Trigger rules belong to the battle**: `state.triggers` (`BattleTriggers`) holds plain-data
    `TriggerRuleSpec`s (id, kind, owner, params; serializable). What a kind does is a `TriggerRuleKind`
    registered on `BattleServices.trigger_kinds`; add rules only with `trigger_kinds.install(state, spec)`
    (validates). `StateTriggerProvider` builds them; services hold no per-battle rules. New reactions are new
    kinds (or data-driven providers later), never edits to `DamageService`. Tests: `TriggerFixtures.install`.
  - Every damage application records a `ValueTrace` (each step and contribution with its source),
    carried by `damage_dealt`. The stat pipeline fills it (`StatCalculator` takes an optional trace).
  - Client previews use `services.damage.preview(state, request)`, not `DamageCalculator` directly.
- **Objectives and VP** (`sim/objectives/`, `data/objectives/<id>.tres`, spec in
  `docs/combat design/objectives-and-victory.md`):
  - A scenario's `ObjectiveSetup` (`BattleScenarioDef.objectives`, null = no VP play) holds the sites (one tile
    each), each side's primary (`PrimaryAssignment`), the secondary pool, the hand size, the VP cap and the
    round limit. `BattleFactory` validates it and builds `state.objectives` (`BattleObjectives`: plain,
    versioned data — site owners, VP per side, primaries, hands of `Mission`s).
  - **`ObjectiveService` (`BattleServices.objectives`) is the only code that changes `state.objectives`**:
    `capture_under`, `score` (the only VP path; emits `victory_points_scored`), `on_event` (primaries, then
    the hands, over a snapshot; a secondary that scores is completed), `on_round_end` (primaries only),
    `deal` (the battle's `state.random`, one roll per mission, none without candidates). A side no longer in
    the battle (`state.side_in_battle`) scores nothing. Readers (victory conditions, HUD) use `BattleObjectives`
    queries; `VictoryPointCap` and `RoundLimit` share `BattleObjectives.top_alliances` (only alliances with a
    side still in the battle).
  - Objective kinds are `ObjectiveDef` Resources, data and evaluator at once (`reacts_to`, `on_event`,
    `on_round_end`, `candidates`, `is_possible`, `describe`), with `ObjectiveContext` holding the shared
    helpers (kill credit `credited_victim`, hostile units). **New objectives are data; a new kind is one class.**
  - Hooks: `ObjectiveTriggerProvider` (a `TriggerProvider`: global capture listener, then the mission listener)
    for events; `ObjectiveStartStep` (`BattleStartStep`: capture, then deal) and `ObjectiveRoundEndStep`
    (`RoundEndStep`: primaries, discard, refill) on `TurnSequencer`. VP endings are the `VictoryPointCap` and
    `RoundLimit` victory conditions (after `LastAllianceStanding`).
  - Events: `site_captured`, `victory_points_scored`, `mission_dealt`, `mission_completed`,
    `mission_discarded` (registered in `BattleEventCodec`). Client: `SitesView` markers; the HUD's VP panel
    follows `victory_points_scored` totals during playback.
- **Deployment / turn 0** (`sim/deployment/`, spec in `docs/combat design/deployment.md`): a battle whose scenario has
  deploy zones opens with turn 0. `BattleFactory` copies the zones into `state.deployment` (`BattleDeployment`:
  zone per side, deploying order, Ready flags; changed only by `TurnSequencer` and `ConfirmDeploymentHandler`).
  - `engine.start_battle` opens it (`TurnSequencer.open_deployment`, sides with a zone and a living unit,
    ascending); `after_action` hands it to the next side after each Ready and runs the normal battle start after
    the last one (so sites are captured under the final positions).
  - Orders `RedeployOrder` / `ConfirmDeploymentOrder` have handlers whose `phase()` is `OrderPhase.DEPLOYMENT`;
    the engine skips the active-actor and cost checks for them (`processor.phase_of`). Battle orders during turn 0
    fail with `BATTLE_NOT_STARTED`.
  - **`DeploymentRules` is the only redeploy legality** (`check_side`, `check_redeploy`, `legal_anchors`,
    `anchor_covering`): handlers, client highlights and the demo's random add use it. `unit_redeployed` is not
    `unit_moved`: it captures nothing.
  - Client: `DeploymentController` (turn-0 taps, through `TapDetector` and `OrderRunner`, shared with
    `SandboxController`), `DeploymentPanel` in the HUD; the sandbox hands over to `SandboxController` on
    `finished`. Demo add/remove never touches the sim: `SandboxArmyEditor` edits the scenario and the sandbox
    rebuilds the battle.
- **Map generation** (`sim/mapgen/`, `data/mapgen/`, spec in `docs/combat design/procedural-battle-maps.md`):
  - `MapGenerator` (`BattleServices.mapgen`, `GENERATOR_VERSION`) runs `MapGenStep`s (frame, blueprint, lanes,
    fill, features, cleanup) over a `MapCanvas`. **Every canvas write is an orbit write** through a `MapSymmetry`
    (`PointSymmetry`, `MirrorSymmetry`), so maps are exactly symmetric by construction; never write a single cell.
  - Its own RNG `MapGenRandom` (seeded from seed + attempt) never touches `state.random`; noise is integer
    `IntNoise` (no `FastNoiseLite`, no floats).
  - Loop: `MapMeasurer` → `MapMetrics` → `MapChecks` (`MapCheck` → `MapIssue`) → `MapRepair`s (only the first
    failing check per round; a repair reading the metrics acts once per measurement) → reroll → the preset's
    skeleton fallback. Steps, checks and repairs are registered on the generator: **new presets are data; a new
    step, check or repair is one class.**
  - Reachability comes only from the movement rules: `ProbeBoard` (an empty `BattleState` + probe units) and
    `AnchorGraph` (neighbours cached once per map and size from `cost_of_step`); `MinCut`, `RouteFinder`,
    `DeployPacker` run on it.
  - Read preset sub-resources only through `lanes_or_default()` / `chokes_or_default()` / `constraints_or_default()`
    (null means defaults).
  - Deploy slots belong to **alliances**. `BattleScenarioDef.deploy_zones` (`DeployZone`: sides + cells) is
    validated by `BattleFactory`; `GeneratedScenarioBuilder` turns a template scenario + `GeneratedBattleMap` into a
    scenario (auto-deploy with the same `DeployPacker` as the capacity check, template placement order, sites `A`…;
    slot 1 packs as slot 0's image under the map's symmetry). `FrameStep.depth_for` sizes the zones from
    `deploy_area` up front. Tools and golden/sweep tests build requests with `MapGenRequest.simple`.
  - Objective sites come from `MapGenObjectiveSlot`s (count, `depth` / `lateral` ‰ bands, `on_lane`) placed by
    `SitePlacer` (one routine for blueprint and lane slots): random picks in the representative half, always with
    their mirror twins, spaced and kept clear of zones and walls; a map whose slots placed nothing gets the centre
    (`SitePlacer.place_centre_fallback`, `metrics.centre_fallback_site`). Keep-open and barrier areas can vary per map
    (`MapGenAreaRule.grow_x` / `grow_y`, `rough_depth` / `rough_pct`) through `AreaShaper`; lane rows via
    `MapGenLanes.lateral`.
  - Bump `GENERATOR_VERSION` (now 2) when the golden maps (`tests/sim/mapgen/test_map_presets.gd`) change.
- **Actors** (`sim/actors/`, specs in `docs/combat design/units-and-stats.md` and `commanders-in-battle.md`): the
  things that take turns come in two sibling kinds, **units** (stacks on the grid) and **commanders** (one per
  side at most, off the grid).
  - The three class families mirror each other: data `ActorDef` → `UnitDef` / `CommanderDef`; compiled
    `ActorType` → `UnitType` / `CommanderType`; runtime `BattleActor` → `BattleUnit` / `BattleCommander`.
    Base classes never reference their subclasses. `BattleActor` holds `id`, `side`, `stats`, `pools`
    (`ActorPools`) and `tags` (`ActorTags`), plus `speed()` and `is_commander()`.
  - `ActorTypeCompiler.compile` is the **one place** for `parent` inheritance and validation (stats and tags
    must exist in the holder's catalog; a commander def with `hp` or a unit def with `magic` is an error).
    `UnitTypeCompiler` is a thin wrapper adding `movement_mode` / size. `ActorTypeRegistry` holds the
    compiled types. `ActorParts.build` makes stats, tags and pools for both kinds (passives before pools).
  - `state.actor(id)` finds a living unit or a commander whose side still has a living unit;
    `state.unit(id)` finds grid units only. Turn flow, triggers and the HUD use `actor`; grid, occupancy,
    movement and attacks use `unit`. `sorted_actors()` is the deterministic iteration.
    Commander ids follow the unit ids, in ascending side order.
  - A commander **leaves the battle with its side** (`side_in_battle(side)`: no living unit), like a dead stack.
    Commanders never count for victory and never occupy the grid. Scenarios place them with
    `CommanderPlacement` (`BattleScenarioDef.commanders`).
  - **Tactics Points** are a side-wide pool (`state.side_pool(side, &"tactics_points")`), capped by the
    commander's `max_tactics_points`; a side without a commander has none. Units keep their own `energy`.
- **Unit data**: one `data/units/<faction>/<family>/<id>.tres` per type (`UnitDef`), one `data/commanders/<id>.tres` per
  commander (`CommanderDef`). `stats` lists only non-default values; variants set `parent` and list only
  differences (`tags` adds, `tags_removed` removes). Compiling yields a shared `UnitType` / `CommanderType`; a
  `BattleUnit` holds `type`, `stats` (`StatBlock`), `health` (`StackHealth`) and `pools`. `count` comes from
  the placement or army, not the unit type. `test_data_integrity.gd` compiles every unit and commander file.
- `StringName` `<` compares internal pointers, not text, and the order changes between runs. Sort
  `StringName`s with `sort_custom` on `String(...)` for deterministic order.
- Grid conventions: cells are `Vector2i` with origin top-left and y down. A unit's position is its **anchor**
  (top-left of its square NxN footprint). Steps cost **2 orthogonal / 3 diagonal**. Unit `move` is in tiles,
  and the budget is `move × 2`. These constants live only in `GridMath`.
- Expected failures are returned as values (`SimResult`, `OrderResult` codes), never `push_error`: GUT fails a
  test on any unexpected `push_error`. Keep `push_error` for programming errors (e.g. an abstract method
  that wasn't overridden).
- **Shared by battle and adventure map:** `SimEvent` / `SimOrder` (`sim/core/`) are the bases of both families; `OrderResult.Code`
  is one list, worded for players in `RejectionText`; `EventPlayer` (`client/events/`) plays any `SimEvent`.
- Client playback: views register an animation per event type on an `EventPlayer` (one handler per type and player); controllers
  `await player.play(result.events)`.
- **Unit visuals and animation** (`client/units/`):
  - `UnitVisualDef` (data, `client/units/visuals/<faction>/<family>/<unit id>.tres`): the model scene, board
    `height` (1x1 infantry 1.3), `yaw_degrees`, `vfx` / `vfx_tint` (see VFX), `hurt_body` (see Melee contact) and `clips`: semantic
    `UnitAction` → `ClipSpec` (clip name, section `from`/`to`, `speed`, `loop`, `impact` and `wait` shares; melee
    `strikes`, the `lunge_in` / `lunge_out` window and the `step` its feet walk). `attack_steps` = more melee clips, for longer
    steps (a horse must not slide); `MeleeLunge.choose` picks one, `play(action, option)` plays it. `UnitAction.FALLBACK` is the
    one fallback table (`attack_melee` / `attack_ranged` / `cast` → `attack`); `ClipResolver.resolve` picks a clip
    the model actually has (a missing clip = unmapped, no error). `UnitVisualCatalog` (load once in the composition
    root) finds a unit's visual by id, else its nearest ancestor's (upgrades look like their base).
  - `UnitFigure` (Node3D, front = +Z) has two interchangeable kinds: `ModelFigure` (the model, scaled to `height`;
    one-shots return to idle, death holds its pose; its body bounds skip meshes on a `BoneAttachment3D`, so weapons
    don't change its size) and `BlockFigure` (the placeholder box). Figures only
    `play(action) -> FigureTiming` (duration / impact / wait, plus the melee strikes in seconds and board metres and the
    lunge window; `none()` = nothing to play), `set_moving`, `freeze()` (stand still for good, costs nothing per frame) and report `top_height` / `hit_volume()` (the body in its
    current pose). `FigureFactory` is the one place that picks the kind. `UnitView` = figure + side-coloured base ring +
    label; `face` / `turn_to` / `set_lunge` / `knock` move **the figure only**, so the view, ring and label stay on the
    cell and nothing has to put them back.
  - **`GroundMark`** (`client/marks/`) makes every round mark on the ground (base rings, site rings, selection disc, flat icons): a
    square of two triangles with a shader, in metres. Don't build rings from meshes.
  - `UnitsView` is the stage (views by id, `position_for`, `take_view`, `spawn`, `wait`); it holds no animation
    code. **One `EventAnimation` subclass per event type** (`client/units/animations/`), registered by
    `UnitEventAnimations.register(player, stage, vfx)`: animating a new event = one class + one line there. `PathWalk` walks any
    `UnitView` along cells (units and heroes), `FigureFactory.figure` makes any figure. Generic
    effects (path tweens, lunge, popups, squash when there is no death clip) live in the animations, so every
    figure kind animates the same way; projectiles, bursts and cell flashes are VFX.
  - **Melee contact** (`client/units/contact/`, authoring in `docs/art/unit-models.md`): weapons and bodies have hit shapes
    that are **plain data, not physics**: `StrikeMark` (when a strike lands and the weapon's line then) and `HurtBody`
    (capsules on bones). `StrikeContact` is the one contact solver (pure: how far to step so that the weapon sinks 5 cm
    into a `HitVolume`, and where they touch); `MeleeLunge` (pure) turns a `FigureTiming` into the offset at every moment,
    each strike with its own step that ends exactly at the strike (no strikes = a bump with the figure's own front).
    `AttackAnimation` plays it on one frame clock (`UnitsView.next_frame`), in step with the clip, and returns at the last
    strike, so the damage reaction starts in that frame; the step back runs on its own.
    The data is **measured, never typed in**: `tools/measure_unit_contact.gd` (over `ContactMeasurer`). `test_melee_contact.gd`
    checks every melee visual against every visual's real mesh. Engine mesh baking needs a renderer, so the measurer
    skins on the CPU (works headless).
- **VFX** (spec in `docs/combat design/vfx.md`): client-only, never touches the sim.
  - `client/vfx/` is generic and knows nothing about battles. A `VfxDef` (`client/vfx/defs/<id>.tres`, `id` = file
    name) is up to four phases (`launch` / `travel` / `beam` / `impact`), each a `PackedScene` whose root is a `VfxPiece`
    (a beam's is a `VfxBeam`, stretched from source to destination), plus a `VfxTrajectory` (null = `StraightTrajectory`) and timing (`travel_seconds(distance)`). A piece owns its
    lifecycle (`apply_tint`, `play_once`, `stop` → particles off, `hide_on_stop`, `fade_on_stop`, self-free), all on
    tweens bound to itself. **`VfxPlayer` (over a host Node3D) is the one place that spawns, moves and retires
    pieces**: `spawn`, `play_once`, `play_shot` (coroutine, returns on arrival + `impact_hold_seconds`),
    `play_impact`. Pieces face their destination with +Z.
  - `BattleVfx` (`client/units/vfx/`) picks the effect: the unit's `UnitVisualDef.vfx` slot (keyed by `UnitAction`,
    read with `UnitAction.lookup` along the clip fallback chain), an ability's `AbilityVisualDef`
    (`client/abilities/visuals/<ability id>.tres`, `AbilityVisualCatalog`), else `BattleVfxDefaults`
    (`battle_vfx_defaults.tres`: default shot, cell flash). Create it once per stage in the composition root and
    pass it to `UnitEventAnimations.register`. `AbilityVisualDef.to_area_end` runs the effect to the end of the covered
    line; `hits_together` has all targets hit at once (`AbilityHitGrouping`, an `EventGrouping` of `EventPlayer`:
    lanes of events played side by side; everything else plays in order). `UnitsView.visual_for` / `vfx_tint` give the animations their data.
  - **A new effect is data** (piece scenes + a def); a new trajectory is one class. `test_vfx_data.gd` enforces the
    budget: `CPUParticles3D` only, no lights, ≤ 64 particles per piece and ≤ 160 per def, `fade_seconds` ≥ every
    particle lifetime. Shared particle materials and the soft-dot texture live in `client/vfx/materials/`.
  - Client content catalogs index by id through `IdCatalog.build` (`client/content/`). Tests: `VfxFixtures`
    (`tests/helpers/`) builds fast piece scenes, defs and a `BattleVfx`.
- **Camera** (`client/camera/`, spec in `docs/combat design/camera.md`): generic, knows nothing about battles.
  - `CameraRig` (Node3D) keeps a `target` and a `current` `CameraPose` (focus, normalised zoom 0 = near, yaw) and
    eases `current` toward `target` (`advance`, frame-rate independent). Inputs change the target only through its
    verbs: `zoom_at(delta, screen_pos)` (the ground under the point stays there), `pan_screen(from, to)`,
    `pan_view(offset)`. `frame_area(rect)` sets the bounds and frames the area fully zoomed out, with no easing.
  - The geometry is pure `CameraMath` (exponential distance, pitch curve, `transform_for`, `screen_ray_direction`,
    pinch scale → zoom); tuning is a `CameraProfile` `.tres` (`client/camera/profiles/`). Bounds are a
    `CameraBounds` strategy (`RectCameraBounds`).
  - **Controls are `CameraInput` strategies** (`client/camera/inputs/`: `TouchGestureInput` over the pure
    `TwoFingerGesture`, `WheelZoomInput`, `MouseDragPanInput` (right-button drag, `pan_screen(..., immediate)`,
    no easing), `KeyboardCameraInput`), installed by the composition root
    (`CameraInputs.create_default()`); a new control is one class. The rig keeps them in an untyped `Array` and
    never names an input class (acyclic). Key actions are `CameraInputActions` (registered at runtime if missing).
  - A second finger emits `CameraRig.gesture_started`; the sandbox wires it to `SandboxController.cancel_tap()`, so a
    pinch is never a tap. `GroundPlane.intersect` is the one ray-vs-ground code (also `CellPicker`).
- **Combat UI** (`client/battle/`, spec in `docs/combat design/combat-ui.md`): client-only.
  - The board is three layers, each restylable alone. **Ground**: `GroundView` (one plane over the board plus the
    apron, `GroundStyle`) drawn by `ground.gdshader`; a retexture keeps its uniforms (`terrain_map` from
    `TerrainMap.build_image`, `board_cells`, `cell_size`, `apron_color`). **Obstacles**: `BoardView` blocks for raised
    terrain only; see-through terrain (`TerrainPalette.alphas`, forest) is alpha-blended above the overlay.
    Transparent draw order is fixed by `RenderOrder` priorities (overlay −3 < marks on the ground −2/−1 < see-through
    blocks and VFX 0 < world labels 1/2), never by distance: every `Label3D` goes through `RenderOrder.world_label`.
    **Overlay**: `HighlightView` = one quad (`OverlaySurface`) drawn by `overlay.gdshader` from a per-cell RGBA8 data
    texture (`HighlightGrid`: R/G = layer bits 0–15, B = footprint key, A reserved), plus the grid and board edge.
  - Controllers use only `HighlightView.show_cells` / `show_footprints` / `clear` / `clear_all` (`ping` is called
    only by `BattleSandbox`, for the turn feed); tests read `cells_in(layer)`. **Layers are data**:
    `highlight_theme.tres` rows (`HighlightLayerStyle`: kind, fill, edge, pattern, pulse; order = draw order, ≤ 16). A new layer is a theme row + a `LAYER_` constant. *Footprint* layers
    outline each unit (units only); *area* layers outline the region. Chosen cells (`destination`) are an area layer,
    so a footprint key always belongs to the unit standing there. The ping survives `clear_all`.
  - Shared UI (`client/ui/`): `HudColumn` is the one side panel (scrolls, touch-sized, no focus) and holds the box style
    (`flat_box`); `TouchButton.make` / `solid` makes every button; `ModalPanel` is every panel over a dimmed screen (options,
    windows, menu; `ModalPanel.ask` for a question).
  - HUD components live in `client/battle/hud/`; `SandboxHud` composes them. Debug-only widgets are marked with
    `SandboxHud.mark_debug(node)` (`DebugUi` group, toggled by `DebugToggle` / F3); real UI is never marked.
    `PointerTooltip` shows previews / rejections at a screen point, rejections in the player's words (`RejectionText`,
    keyed by `OrderResult.Code`; the sim's message only in the debug status). Hover is real mouse motion only
    (`PointerKind.is_hover`: no emulated touch, no button held). `TurnFeed` (bottom centre, `SandboxHud.turn_feed`)
    draws `TurnFeedModel.entries(state)` as `ActorIcon`s; its root ignores the mouse so the board beside the strip
    stays tappable. HUD controls take no focus (arrow keys pan the camera) and are ≥ 52 px for touch.
- **Display options** (`client/options/`, spec in `docs/ui/display-options.md`): window size, fullscreen, UI size.
  - The UI size is `Window.content_scale_factor`, set only by `DisplayOptions`. **UI sizes in code are canvas units, not
    pixels**; `UiScale` limits the factor so that `MIN_CANVAS_WIDTH` units stay (raise it when a HUD gets wider).
  - `Main` puts `DisplayOptions` under the root window (`DisplayOptions.in_tree(tree)`), **never as an autoload**: tests
    and capture tools must not start with the player's choices. `GameWindow` is the only code that moves the window.
  - Tests: `OptionsFixture` (own settings file, `FakeGameWindow`, hides GUT's window, which otherwise takes the clicks);
    call `restore()`. A modal over the board needs `mouse_force_pass_scroll_events = false`, or the wheel zooms behind it.
- **Godot 4.7 leak traps** (it reports scripts "leaked at exit" and GUT output shows `ObjectDB instances were
  leaked`): don't name a script's own `class_name` inside its instance methods (call its static functions
  unqualified). In a script that extends another sim class, static constructors / `from_dict` use bare
  `new(...)`, never `OwnClass.new(...)` (Godot 4.7.2 load-order leak). Don't build typed arrays of
  sim classes in Node scripts (`var orders: Array[BattleOrder] = []` + `append`); use an untyped `Array` there.
  A `Resource` script whose static `load()`s its own `.tres` and returns its own class
  (`static func load_default() -> BattleVfxDefaults: return load(PATH)`) leaked at exit when referenced from a
  test helper; load such a resource from the caller instead (`create` constructors returning their class are fine).
  Also keep script references acyclic where cheap (e.g. `Condition.validate` takes the registries, not
  `RulesData`; `DamageService` depends on `DamageHookSource`, not the trigger registry; `PassiveAbilities`
  works on a stat block and tag set, not `BattleUnit`). Bases referenced by data defs (`AbilityDef` →
  targeting/cost/operation) take `RefCounted` state/actor params and cast in the leaves, to keep the script
  graph acyclic.
  A `static var` that still holds a lambda when the engine shuts down crashes it (a segmentation fault after all tests have passed):
  set it back to `Callable()` in `after_each`.
  After a change, check the full GUT run, single test files with `-gselect` too (a leak can show only in
  isolation), and the `--verbose --quit-after` boot for leak warnings.

### Adventure map: how it fits together

Specs: `docs/strategic design/adventure-map.md` (structure), `items-and-map-sites.md` (objects),
`strategic-map-generation.md` (templates, generator, fairness, file, preview), `world-map-view.md` (scale, camera, looks,
tapping), `map-turns-and-orders.md` (days, clashes, movement, contact), `heroes.md` (stats, levels), `hero-talents.md`, `armies.md`
(stacks, mercenary camps), `resources-and-economy.md` (market), `neutrals.md` (guards, unit power); `docs/ui/match-screen.md` (controls, HUD,
windows, hot seat); `docs/art/strategic-map-graphics.md` (how the graphics are drawn, their budget, how to add things).

- **Map and match are separate.** `AdventureMapDef` (`sim/adventure/map/`) is written once and never changes during a
  match: terrain and territory layers (one byte per tile), regions, territories (exactly one node each), links, objects,
  guards. Owners, taken pickups and beaten guards are match state (`AdventureState`), never in the map.
- **`AdventureRules`** (`sim/adventure/`) is all adventure content by id, checked on creation. Create it once in a
  composition root (`AdventureRules.load_default()`) and pass it in; read-only, so threads may share it. It also holds every unit
  type, compiled (`unit(id)`), and what one creature of it is worth (`unit_power(id)`).
- **Guards:** the map stores a guard's strength (hand-made maps may store exact stacks). `GuardArmies.of(map, rules, guard)` is the
  only answer to who that is: 1 to 3 unit types by the rows in `data/adventure/guard_armies.tres`, from the map's seed and the
  guard's id, never stored. `UnitPowerTable` reads the powers, which are **balanced by hand**: nothing derives them at run time, and
  no test may depend on the shipped numbers (`ArmyFixtures` makes up units, powers and armies). `UnitNumberTable` is the strict reader of such
  files; `UnitPriceTable` (gold per mercenary) is the second one.
- **Objects are data** (`MapObjectDef`, `sim/data/adventure/`): category, footprint, entrance (the visit tile), claim
  cost, and effect blocks, data and rule at once: `PassiveEffect` (works for the owner: `daily_income`, `income_bonus_pct`) or
  `VisitEffect` (`apply(context)` when a hero enters the visit tile; `window(def)` names its window without doing anything). A new effect kind is one class.
  Effects with a window extend `OpenScreenEffect`: `TradeEffect`, `HireEffect`, `ChoiceEffect` (its options are visit effects themselves).
  `MapObjectDef.offer(TradeEffect)` finds what an object offers.
- **What an army can enter is decided once**, in `AdventureTravel.enter_costs` (terrain cost, solid footprints,
  optionally guard zones blocked or made dearer). Every search is `TileSearch.run(size, costs, sources) -> TileField` on such a
  layer.
- **`AdventureMapValidator.validate` is the only definition of a correct map** (the tiles realise exactly the declared
  links, one node per territory, everything reachable, all content known). It reads only the finished map, so generated,
  opened and hand-made maps go through the same checks. Validate a map from a file before using it. A file can hold
  thousands of entries: the validator looks ids up in tables, never with a search per entry.
- **File:** `AdventureMapCodec` (`.mwmap`: header, checksum, Zstd of the versioned JSON body) and `AdventureMapFile`
  (disk). Content is stored by id; `content_hash` is independent of compression. Changing the body means raising
  `AdventureMapDef.VERSION`.
- **Templates:** `WorldTemplateParser` checks the shape through `JsonReader` (strict: unknown keys are errors, messages
  name the path), `WorldTemplate.validate(rules)` the rules, `WorldTemplateLibrary` loads a folder. The player count is
  the number of `start` regions; the map size follows from the template.
- **Generator** (`sim/adventure/gen/`): `WorldGenerator` runs `WorldGenStep`s over a `WorldGenContext` (a step gives up
  with `ctx.fail(reason)`), builds the map, runs the `WorldCheck`s (any problem rejects the attempt) and measures
  fairness (`WorldMeasurer` → `WorldMetrics`, tolerances in `WorldGenTuning`). The first correct and fair attempt wins,
  else the fairest correct one, else an error with the reason. **A new kind of map is a template, theme or content
  profile; a new step or check is one class.**
  - Randomness only through `ctx.random` (`MapGenRandom`) and `ctx.noise(salt, lattice)`; each use has its own salt.
  - Nothing placed may cut the land: objects go only where `SiteFinder.spots` allows (the ring rule), obstacles never on
    `road` or `trail`.
  - **Each barrier is one thing** (mountain, water, dense forest or ruins): `BarrierStretches.find` divides the blocked
    land (the back of a thick wall belongs to the wall), `TerrainStep` gives each stretch one terrain by the theme's shares.
  - Bump `WorldGenerator.GENERATOR_VERSION` (now 2) when the golden hashes (`test_world_sweep.gd`) change, and repeat the
    sweep. It is not the battle generator's version.
- **Match** (`sim/adventure/match/`): `AdventureServices.create_default()` wires the stateless services.
  - `AdventureState` = what is true on the map (day, stocks, heroes, owners, taken, beaten); plain data, `copy()` goes through
    `to_dict`. It shares an `AdventureMapIndex` (step costs, visit tiles, guard zones) with all its copies. Only order handlers,
    visits and day-end steps change it.
  - `AdventureMatch` = the true state, turn mode, open turns, votes, news and the order log. **`AdventureEngine.submit(match,
    order)` is the only way in.** Orders act on the player's own copy (`PlayerTurn`); when a group of players has ended the turn,
    `ClashFinder` compares every pair, the turns without a clash are repeated on the truth in player order (all of a turn or
    nothing; `adventure.state` is then a new object), and clashed players play again as groups of one. One-after-another turns are
    nothing but groups of one: don't add code per mode.
  - **A day that counts is exactly the day its player saw.** `ClashFinder` guarantees it by playing each pair in both orders;
    `test_a_day_that_counts_is_the_day_the_player_saw` checks it with random walks. Extend that test with every new order type.
  - `view_of(match, player)` is all a player may know; others learn of events through `take_news`, filtered by
    `AdventureEvent.audience()`. An event about something only one player can use a day overrides `used_id()`, so that a clash can
    name it.
  - A new order that changes the map = an `AdventureOrder` + an `AdventureOrderHandler` registered on the engine + the codec.
    Every order and event type goes into `AdventureOrderCodec` / `AdventureEventCodec` (`test_adventure_codecs.gd` finds missing
    ones). New work at day end is a `DayEndStep`.
  - **Contact** (`sim/adventure/contact/`): a `ContactRule` says whom a step meets (`met`, pure) and what comes of it.
    `MoveHeroHandler` and `RoutePlanner` use the same rules, so a route shown is a walk the rules accept. An order ends at the first
    meeting; the hero keeps its movement if everybody it met is gone (`clears_the_way`: a beaten guard). `NeutralBattle` is the
    seam to the tactical battle (`AutoWinBattle` until then). `VisitService.arrive` is the only code that claims and takes things.
  - **Orders at a place** (trade, hire, choose) extend `SiteOrder`; `SiteOrderHandler` has the shared rules (own hero, standing at the visit
    tile, thing not gone, offers this), a subclass only `_offer_type`, `_check` and `_carry_out`. They run through `VisitContext`
    (`gain`, `pay`, `gain_experience`, `use_up`), like visit effects.
  - **What is on offer is a pure function of the state**, asked by the rule, the window and the HUD alike: `TradeRate.of`, `HireOffers`
    (camp stock and prices), `TalentOffers.of`. Nothing waits for an answer: a chest stays until something is taken, and open level-ups are
    `level() - 1 - talents`. So a day can always end.
  - **Heroes:** `AdventureHero` has an army (`HeroArmy`), experience, talents and map stats (`stat(HeroStatIds.X)`: a `StatBlock` on
    `data/stats/hero_stat_catalog.tres`, rebuilt from its talents). Only `HeroGrowth.gain` gives experience. A talent (`TalentDef`) is data:
    requirements + stat modifiers; ranks and perks are the same thing. A new stat needs an id in `HeroStatIds` and a place that asks for it.
  - **Randomness:** only `AdventureState.random_for(salt, id, nth)`: worked out from the match's seed, the same answer on every copy and after a
    rewind, nothing stored. For chances within a day (battles, later): one generator per player and day, never a shared one.
- **`WorldMapView`** (`client/adventure/world/`, client-only) is the map on screen: `build(map, rules, places)`,
  `set_view_distance` (every frame, from the rig), `pick(camera, screen_pos)`, `show_grid`. It composes the parts and
  switches the looks (`WorldLook`, pure: strategic from distance 62, back below 56, region tint from 45). The logic is pure
  and tested; views only turn it into nodes:
  - **Looks are data:** `world_style.tres` (`WorldStyle`: one `TerrainLook` per terrain id: ground layer, shape, decoration
    rules) and `map_marker_theme.tres` (`MapMarkerStyle` per object id, plus `guard` and `hero`: token, block size, or a
    `model`, or a `flat` icon). A new terrain or object needs a row there; unknown ones get the fallback.
  - **Guards** are drawn by `GuardsView` as their leading unit up close, from distance 40 on as flat icons (`WorldLook`,
    `DistanceSwitch`); `WorldMapView.unit_visuals` (set by `WorldScreen`) null = always icons.
  - **Heights:** all land and water is flat, only mountains rise. `TerrainRelief` holds the heights (mesh and picking read
    the same), `TerrainMesher` makes the triangles (no cracks; mountains cast shadows from a coarser mesh of their own).
    `WorldScale.max_height` is the one height rule (nothing hides more than 1 tile behind it); it holds for mountains and
    every object style.
  - **Ground:** one material for all land. `world_ground.gdshader` blends the 4 nearest tiles, draws roads and water, and
    reads one pixel per tile (`TerrainTiles`). Meshes have no normals: the shader derives them.
  - `MapPlaces` says what stands where (from a map, or from a match's state; `remove` keeps it up to date),
    `MapBlockMeshes.boxes` how big it is. **What you see is what you
    tap:** `WorldPicker` takes the first thing the ray meets of these boxes, the relief and the props of `DecorScatter`
    (their real triangles; a prop means the tile it grows on), all from the same source as the drawing.
  - **Decoration is never saved:** `DecorScatter` works it out from the map's seed, per tile, clear of everything one can
    visit. What blocks an army is always a terrain, never a prop.
  - Budget (UHD 630, 1280x720, largest map): 3D look 16.6 ms, 200 draw calls, 250k triangles; strategic 8 ms, 60 draw
    calls; build 2 s. In this renderer a shadowed sun draws everything twice, so new full-screen shader work counts double.
- **Preview:** `MapPreview` is the composition root; `WorldGenJob` runs the generator on a worker thread (leaving the scene
  cancels the request and waits). The strategic look's graph: `MapGraphModel` (pure) → `MapGraphView`.
  `MapInspector.describe` is the text for a tile.
- **Screens with the map** extend `WorldScreen` (camera rig, `WorldMapView`, taps as the signal `tapped`, `follow`): the preview and
  the match.
- **Match screen** (`client/adventure/match/`): `MatchScreen` is the composition root. `HotSeat` hands the screen from player to
  player (curtain, news, turn), `HeroController` is one player's turn (tap, route, order), `MatchStage` shows a state and follows
  events (`HeroesView`, `OwnerFlagsView`, places), `RouteView` draws the route, `MatchHud` composes the parts in `hud/`,
  `MatchText` words things. After every hand-over the views are rebuilt from the state.
  - **`HeroController.perform(order)` is the one way an order goes to the engine and back on screen** (events, HUD, then the talents of a hero
    that went up a level); windows get it as `InteractionContext.perform`. `MatchWindows` opens every window.
  - Hero looks: `client/adventure/heroes/visuals/<id>.tres` (`HeroVisualDef`: a `UnitVisualDef` and a portrait).
  - Windows are data: `client/adventure/screens/defs/<id>.tres` (`InteractionScreenDef`), opened by `InteractionScreens.open`.
    Without a scene a def is a placeholder; a real screen's root extends `InteractionScreen`: override `_fill` (once) and `_refresh` (after every
    order), order with `await _perform(order)`, which keeps the window from being used or closed meanwhile. `MarketScreen`, `HireScreen`;
    `ChoiceScreen` (cards; `ChestScreen`, `TalentScreen` only list their choices).
  - Widgets: `AmountPicker`, `ChoiceCard`, `IconTile` (picture or letters), `IconBadge` (`client/ui/`); `ResourceChip`, `UnitBadge`, `ArmyRow`
    (`client/adventure/`). Buttons inside a window are `TouchButton.solid(…, TouchButton.IN_WINDOW)`: `PLAIN` is the window's own colour. Pictures: `UnitVisualDef.portrait` (`tools/unit_portraits.gd`), `talent_icons.tres`, a resource's pile in
    `map_marker_theme.tres`.
- `NodeChildren.clear(node)` (`client/`) empties a view before it is built again.
- Tests (`tests/helpers/`): `AdventureMapBuilder` builds maps from ASCII (`doc_example()`, `crossing_example()`);
  `MatchFixtures.three_homes` is the map of all match tests (its picture has every id and coordinate); `SiteFixtures` (market, camp, chest) and
  `TalentFixtures` make up what places and levels offer, so that balancing breaks no test; `MatchDriver` plays through
  the engine, `MatchScreenDriver` by tapping the screen; `UiDriver` finds and presses buttons.

### Determinism rules (needed for server authority and replays)

- All randomness goes through one seeded `RandomNumberGenerator` that belongs to the game/battle state, with
  its seed and state saved with it. Never use global `randi()`/`randf()`/`randomize()` in `sim/` or `ai/`.
  In battles this is `state.random` (`BattleRandom`; `to_dict`/`from_dict` keep the 64-bit state exact).
  `test_battle_random.gd` pins golden values, so an engine RNG change shows up as a test failure.
- No `Time`, `OS`, frame delta, or engine physics in sim logic. Gameplay values are integers.
  Floats are for presentation only.
- **Jolt physics is for visuals only.** Line of sight, cover, reach, and pathfinding are computed on the grid
  inside `sim/`, never with physics raycasts or collision shapes.
- Iterate collections in a defined order (sorted IDs). Don't depend on insertion order or on which order
  orders arrived in.
- A match is fully reproducible from: initial state + seed + the ordered log of accepted orders.
  **Replays** are built on exactly that, so keep the order log complete and versioned.

### Multiplayer model

- Clients send **orders**. The server validates them against authoritative state, stores them, resolves
  the turn or activation when it's complete, persists the new state and events, and notifies players.
- Players must not see other players' unfinished turns. Never send them to clients.
- Players close the app between turns (mobile), so all game state lives on the server. A client must be able to
  rebuild its whole view from a server snapshot plus events.
- Version the protocol and saved state, because Android and Windows clients may run different builds.
- Database: not chosen yet. Godot has no built-in Postgres client, so pick a GDExtension or addon, or a thin
  sidecar service, when the server is built.

## Platforms

- Windows and Android are first-class. Every feature must work with **touch**: no interactions that only work
  with hover or right-click, generous tap targets, and gestures for camera pan, zoom and rotate.
- **Compatibility renderer** (`renderer/rendering_method="gl_compatibility"`) on every platform. Avoid
  Forward+/Mobile-only features (SDFGI, volumetric fog, etc.). Textures import with ETC2/ASTC as well as
  S3TC/BPTC (`rendering/textures/vram_compression/import_etc2_astc=true`).
- Battle lighting lives in `client/battle/lighting/` (`battle_lighting.tscn`: `WorldEnvironment` with
  `battle_environment.tres` + one shadowed `Sun`); battle scenes and `tools/vfx_preview.gd` instance it. Ambient is a
  flat colour (not the sky), tonemap AgX. Keep one shadowed light; extra lights shadowless. Flat ground and markers set
  `cast_shadow` off.
- Window stretch is `canvas_items`/`expand`. Anchor UI for phone and desktop aspect ratios.
- Mind Android performance budgets: draw calls, poly counts, texture sizes.

## Assets

- 3D models are `.glb` generated with **Meshy.ai**. AI-generated meshes are often dense and messy, so reduce
  them to a low-poly budget (decimate or remesh) and check their scale, orientation and pivot before committing.
- **Unit models** (step by step: `docs/art/unit-models.md`): the untouched Meshy export stays in `raw_assets/`; the
  project copy is `assets/units/<faction>/<family>/<id>.glb` with `import_script/path` =
  `res://tools/import/meshy_unit_import.gd` (clips named Idle/Walk/Run loop, materials single-sided), extracted
  textures VRAM-compressed with `process/size_limit=1024`. Budget: ≤ 6000 triangles × size², textures ≤ 1024².
  `test_unit_visual_data.gd` enforces the import settings, the budget, the loops and every visual's clips, hit shapes
  and strikes.
- Keep visual-only data (models, materials, animations) separate from sim data. Unit stats and rules data must
  not live inside scenes or `.glb` imports.

## Commands

Godot executable (4.7.2, console build, not on PATH):
`D:\army\core\Godot_v4.7.2-stable_win64_console.exe`. Below, `godot` stands for that path. In PowerShell:
`$g = "D:\army\core\Godot_v4.7.2-stable_win64_console.exe"; & $g ...`. Run from the repo root.

Blender 5.3.1 (for model edits, headless only; not on PATH): `D:\army\core\blender-5.3.1-windows-x64\blender.exe`.
Run scripts with `blender --background --factory-startup --python <script.py> -- <args>` (see `docs/art/unit-models.md`).

- Open editor: `godot --path godot_files -e`
- Run the client: `godot --path godot_files` (opens the battle sandbox)
- Headless boot check: `godot --headless --path godot_files --quit-after 120`
- Regenerate the demo map and scenario: `godot --headless --path godot_files -s res://tools/generate_demo_content.gd`
- Preview generated maps: `godot --headless --path godot_files -s res://tools/mapgen_preview.gd -- --preset=open --seeds=1..5 [--size=small|medium|large] [--footprint=1..3] [--sweep]`
- Give new units a starting power and price (keeps hand-made values; `--table=power|prices` only one file, `--all` overwrites them, `--drop` takes out units that are gone, `--dry-run` only prints): `godot --headless --path godot_files -s res://tools/unit_power.gd`
- Render units' pictures for armies and lists (windowed), then `--import` and set `portrait` in the visual: `godot --path godot_files -s res://tools/unit_portraits.gd -- [--unit=assassin]`
- Preview generated adventure maps: `godot --headless --path godot_files -s res://tools/worldgen_preview.gd -- --template=border_duel --seeds=1..2 [--sweep] [--save=<file.mwmap>] [--dump=<file.json>]`
  (1–5 s per seed; run ranges side by side for a long sweep)
- Capture adventure-map screenshots (windowed; prints draw calls, triangles, frame times; states listed in the script's header): `godot --path godot_files -s res://tools/map_preview_capture.gd -- --capture=<dir> [--template=border_duel] [--seed=1] [--states=near,mid,strategic] [--window=1560x720] [--hud=0] [--ui=150]`
- Capture match screenshots (windowed; same output; states in the script's header): `godot --path godot_files -s res://tools/match_capture.gd -- --capture=<dir> [--template=border_duel] [--states=start,route,walk,market,hire,chest,talents,strategic] [--window=1560x720] [--hud=0] [--ui=150]`
- Rebuild the adventure map's ground textures (30 s) and props, then `--import`:
  `blender --background --factory-startup --python raw_assets/world/build_ground.py -- godot_files/assets/world/ground`,
  `... --python raw_assets/world/build_props.py -- godot_files/assets/world/props`
- Preview a VFX (windowed): `godot --path godot_files -s res://tools/vfx_preview.gd -- --vfx=fireball [--distance=4] [--tint=ff73d9] [--capture=<dir>]`
- Measure a unit's model for melee contact (prints blocks for its visual): `godot --headless --path godot_files -s res://tools/measure_unit_contact.gd -- --unit=assassin [--action=attack] [--weapon-bone=<bone>]`
- Preview a melee attack (windowed): `godot --path godot_files -s res://tools/melee_preview.gd -- --attacker=assassin --target=magi_noviate [--offset=1,1] [--speed=0.25] [--capture=<dir>] [--times=0.3,0.6]`
- Capture combat-UI screenshots (windowed; states listed in the script's header):
  `godot --path godot_files -s res://tools/combat_ui_capture.gd -- --states=selection,feed_expanded --capture=<dir> [--window=1280x720] [--ui=150]`.
  That form is for Git Bash. In PowerShell put `--%` after `& $g` so nothing in the rest of the line is parsed (Windows
  PowerShell 5.1 can drop a bare `--`); `--%` also stops `$variables` expanding, so write the path out:
  `& $g --% --path godot_files -s res://tools/combat_ui_capture.gd -- --states=feed_expanded --capture=C:/tmp/shots`.
  `--window=1560x720` is a 19.5:9 phone in landscape (the same scaled size as 2340x1080).
- Run a scene/server headless: `godot --headless --path godot_files res://path/to/scene.tscn`
- Re-import assets / rebuild `.godot` cache headlessly: `godot --headless --path godot_files --import`.
  Run this after adding scripts with a new `class_name` or new assets, before running headless tests.
- Syntax-check a script: `godot --headless --path godot_files --check-only --script res://path/to/script.gd`

### Tests (GUT 9.7.1, in `godot_files/addons/gut/`)

Tests live in `godot_files/tests/`. Files are named `test_*.gd`, extend `GutTest`, and test functions are named
`test_*`. Settings come from `godot_files/.gutconfig.json` (dirs, subdirs, exit).

- All tests: `godot --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`
- One file: add `-gselect=test_pathfinder.gd`
- One test: add `-gunit_test_name=test_design_doc_worked_example`
- Run `--import` first after adding or renaming any `class_name` script. Otherwise tests fail with
  "Cannot infer the type" parse errors.

GUT exits 0 even when nothing ran. Check the summary for the count of tests that ran, not just the exit code.
Determinism tests should replay an order log twice from the same seed and compare the resulting state.
Don't name test helpers `_process`, `_ready` and the like: GutTest is a Node.

The Godot editor auto-reloads externally changed scripts. Scenes (`.tscn`) open in the editor are not merged:
avoid editing a scene file the user may have unsaved changes in. GDScript diagnostics come from the
godot-tools VS Code extension, which needs the Godot editor running (its language server is on port 6005).
Those diagnostics use the editor's class cache, so they report "Could not find type X" for newly added
`class_name` scripts until the editor rescans. The headless test run is the source of truth.

Android export needs export presets and the Android SDK/JDK configured in editor settings (not set up yet). The map
templates (`*.json`) are exported by default; if maps are ever shipped, presets need the filter `*.mwmap`.

## Repository and editing notes

- The Godot project root is `godot_files/`, not the repo root. `res://` paths resolve relative to it.
- `godot_files/.godot/` (import/shader cache) and `/android/` are generated and git-ignored. Never edit or commit them.
- `.gitattributes` forces LF line endings.
- `project.godot` is best changed through the editor. If editing it by hand, keep the INI-like format and
  `config_version=5`.
- `.tscn`/`.tres` files reference resources by `uid://` and `res://` paths. When moving or renaming files outside
  the editor, update those references and the `.import`/`.uid` sidecar files.
- Use static typing in GDScript (typed variables, parameters, returns, and typed arrays), especially in `sim/`.
