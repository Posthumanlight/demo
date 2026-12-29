# Guard armies: Design and Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (or superpowers:subagent-driven-development) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Heroes keep their movement after beating a guard, every guard is an army of real units and looks like it, and the demo-only units are gone.

**Architecture:** A guard's army is *worked out* from the map's seed, the guard's id and its strength by one pure function (`GuardArmies.of`). Rules, texts and views all call it, so nothing is stored twice. The map file and the generator don't change.

**Tech stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1, Compatibility renderer.

**Spec:** the Design section. Task 3 writes it down as `docs/strategic design/neutrals.md`; this file is copied to `docs/superpowers/plans/2026-12-28-guard-armies.md`.

## Context

- A won fight costs the hero its whole day. The reason for that rule went away with the old turn model.
- Guards are only a number ("strength 600") and a red block. The map format has had a place for their units since M16 (`stacks`), but nothing fills it.
- Five units exist only as demo content without models: Trooper, Veteran Trooper, Gunship, Walker, Titan. They must go before guards are picked from "all units".

## Decisions

**Yours**
- The hero stops at a guard but keeps its remaining points. Meeting another player's hero still ends its day.
- A guard has up to 7 different stacks, picked at random: 90 % one unit type, 7 % two, 3 % three. Two and three need a minimum strength. More types must be possible later.
- On the map a guard is its unit's model, standing still; from farther away the red block.
- **Unit power lives in its own JSON file**, to be balanced by hand later. The first values are derived from damage and toughness.

**Mine (tell me if any is wrong)**
- **Breakpoints 500 and 800 instead of 5000 and 10000.** Guards today have a strength of 130 to 1000, so with your example numbers no guard would ever be mixed. They are data, one line each. Expect only one or two mixed guards on a Border Duel map, and three types only on the two bigger templates.
- **Where a type count isn't allowed, its share is spread over the others:** from 500 to 799 it is 93 % one type and 7 % two.
- **The game only reads the JSON.** The formula, √(toughness × damage), lives in a small tool that fills in units without a value and never overwrites yours (unless told to with `--all`). So changing a unit's stats doesn't change its power by itself.
- **A unit without a power is an error** that names the tool, so a new unit can't be forgotten.
- **5 to 40 creatures per stack.** So weak guards get weak units and strong guards strong ones, without a list to maintain.
- **Several types share the strength equally**; the strongest unit is the one you see on the map.
- **Line Shot, Anti-Infantry and the tags Titan, Walker and so on stay**, though no unit has them now. Rules, tests and docs use them, and they are not units.

## Issues to know about

1. **All guards are Empire units**, the same as the heroes' side, until there are more factions. A guard can even be a Magi Synesis, the model that stands in for heroes. Guards therefore get a red ring; heroes have a name and their player's colour.
2. **Guards are still beaten without losses.** A hero with enough movement can now clear several a day, so maps open up faster until battles are connected.
3. **Adding or changing a unit changes who guards existing maps.** Harmless now. When matches are saved, the armies must be written into the match (noted in `neutrals.md`).
4. **No flying unit and no 3×3 unit is left in the game.** Those rules stay, tested with units that exist only in tests.
5. **Power numbers are small whole numbers** (Noviate 8), so one step is a big change for weak units (about 12 %). If that is too coarse once you balance by hand, power and guard strength can both be scaled up by ten.

**Resources needed from you:** none.

## Design

### Movement
`ContactRule.clears_the_way()` already says whether those met are gone afterwards (guard yes, hero no). That becomes the one condition: **the hero loses its remaining movement only if somebody it met still stands in the way.** `MoveHeroHandler` and `RoutePlanner` both ask it. An order still ends at the first fight; the rest of the route is offered again and one tap walks on.

### Choosing an army
1. A guard with exact `stacks` (hand-made maps) keeps them.
2. Else roll the number of types among the rows of `mixes` whose `min_strength` is reached, by `weight`.
3. Each type gets strength ÷ types. Fitting are all shipped units with `count = round(share ÷ power)` in 5–40. Draw different ones; if fewer fit, the army has fewer types. If none fits, take the unit whose count is nearest to the range (at least 1 creature).
4. Strongest unit first.

| Strength | Magi Noviate (8) | Magi Synesis (10) | Assassin (26) | Katafractes (41) |
|---|---|---|---|---|
| 130 | 16 | 13 | 5 | – |
| 250 | 31 | 25 | 10 | 6 |
| 600 | – | – | 23 | 15 |
| 1000 | – | – | 38 | 24 |

(The number in brackets is the starting power.)

### Unit power
`data/units/unit_power.json`:
```json
{"version": 1, "power": {"assassin": 26, "katafractes": 41, "magi_noviate": 8, "magi_synesis": 10}}
```
Read strictly with `JsonReader`, like the map templates. Checked when the rules load: every shipped unit has a whole number of at least 1, and no unknown unit is listed. The tool's formula: integer square root of `hp × (100 + defence) / 100 × attack × (1 + crit chance × crit bonus)`, at least 1.

### How it fits together

| Part | Job |
|---|---|
| `UnitPowerTable` (`sim/units/`) | Reads the JSON: `parse(text) -> SimResult`, `power_of(id) -> int`, `validate(unit_ids)` |
| `tools/unit_power.gd` + `UnitPowerFormula` (`tools/balance/`) | Fills in missing starting values; `--all` recalculates every unit |
| `ArmyStack` (was `GuardStack`, `sim/adventure/map/`) | Unit id and count; `MAX_STACKS := 7`. Heroes' armies will use it too; the HUD's seven places read this number |
| `GuardArmyDef` + `GuardMix` (`sim/data/adventure/`), `data/adventure/guard_armies.tres` | `min_count`, `max_count`, `mixes` (`types`, `weight`, `min_strength`) |
| `GuardArmies.of(map, rules, guard) -> Array[ArmyStack]` (`sim/adventure/map/`) | The choice. Pure; its own `MapGenRandom` from map seed, a salt and the guard's id |
| `AdventureRules.unit(id) -> UnitType`, `unit_ids()`, `unit_power(id)`, `guard_armies` | All units compiled once at creation; replaces `has_unit` |
| `ArmyText.list(stacks, rules) -> String` (`client/adventure/`, beside `ResourceText`) | "Assassin x12, Magi Noviate x38", for every text |
| `GuardsView` (`client/adventure/world/objects/`) | The guards' figures |

**Reused:** `JsonReader`, `MapGenRandom`, `UnitTypeCompiler`, `StatRegistry`, `UnitVisualCatalog`, `FigureFactory.figure`, `UnitView` (ring), `MapPlaces`, `match_capture.gd`, `TestContent`, `MatchFixtures`.

## Global Constraints

- `sim/`: integers only, no Nodes, sorted iteration, expected failures as values.
- **No test may depend on the shipped power numbers**, or hand-balancing would break the suite: tests of the choice use their own table, tests of texts use guards with exact stacks.
- The generator's golden hashes must not change. If they do, something is wrong: don't raise `GENERATOR_VERSION`.
- Budget (UHD 630, 1280×720, `four_corners`): 3D look ≤ 16.6 ms, 200 draw calls, 250k triangles; strategic ≤ 8 ms, 60 draw calls; building the view ≤ 2 s.
- Leak traps from CLAUDE.md; `--import` after new `class_name` scripts.
- Branch `guard-armies` from `main`; commits `guards: <summary>`. No merge or push without your word.
- **Every task:** failing test → code → green → whole suite → commit. The suite takes 7 minutes in one go: run `tests/sim` and `tests/client` + `tests/tools` side by side, but one after the other if less than 2 GB of memory is free (0.9 GB just now).

## Review Focus

1. A guard and another player's hero met in the same step: movement is lost. `test_a_hero_met_beside_a_guard_ends_the_day` (Task 1).
2. A route longer than a day with fights: the days shown are the days it takes. `test_the_promised_days_come_true` (Task 1).
3. A guard so weak or strong that no unit fits 5–40: still an army. `test_every_strength_gets_an_army` (Task 3).
4. An old map file naming a deleted unit: a clear message, no crash. `test_a_map_with_a_deleted_unit_is_refused` (Task 3).
5. Rewinding a day after a guard was beaten: its figure is back. `test_guards_come_back_after_a_rewind` (Task 5).

---

### Task 1: Movement after a won fight

**Files:** `sim/adventure/orders/move_hero_handler.gd`, `travel/route_planner.gd`, `travel/hero_route.gd`, `contact/contact_rule.gd` (comments), `client/adventure/screens/defs/guard.tres`; docs `map-turns-and-orders.md` §4.2–4.3, `heroes.md`, `docs/ui/match-screen.md`. Tests: `test_move_hero.gd`, `test_route_planner.gd`, `test_match_screen.gd`.

- [ ] Tests: `test_guard_stops_and_is_beaten` now expects `moves == 10` (60 − 50); `test_a_hero_met_beside_a_guard_ends_the_day` (0); `test_walks_on_after_a_fight` (a second order the same day is accepted); `test_today_ends_at_the_first_fight` (steps after it may be day 0 but aren't in `today()`); `test_two_fights_in_one_day`; `test_the_promised_days_come_true` (`border_duel` seed 1, about 100 targets: walk `today()`, plan again, until there; days used = `days()`).
- [ ] Handler: `moves = 0` only if a rule met doesn't `clears_the_way()`. Planner: the same, and `today_steps` ends at the first stop.
- [ ] On screen: `test_one_tap_walks_on_after_a_guard`; the HUD shows what is left. The window says "The hero keeps its remaining movement."
- [ ] Commit.

### Task 2: Remove the demo units

**Files:** delete `data/units/demo/`; modify `tests/helpers/test_content.gd` and the 9 test files that load them; comments that use them as examples (`turn_feed_*.gd`, `sandbox_hud.gd`); docs `combat-map.md` §14, `units-and-stats.md` §4, `abilities.md`, `combat-ui.md`, `objectives-and-victory.md`, `procedural-battle-maps.md`; CLAUDE.md. Tests that define their own "trooper" stay as they are.

**Produces:** `TestContent.unit_of_size(size: int) -> UnitDef`: 1 = Magi Noviate, 2 = Katafractes, 3 = a test-only `colossus`. Replaces the trooper/walker/titan lists in `test_map_generator.gd`, `test_map_sweep.gd`, `test_generated_scenario.gd`.

- [ ] First `test_every_shipped_unit_has_a_visual` in `test_unit_visual_data.gd` (fails on the five demo units).
- [ ] Delete the folder. `test_passive_abilities.gd` gets a test-only `gunner` with the two shipped abilities, against Magi Noviate (infantry), Magi Synesis (inherits it) and Katafractes (cavalry, no bonus). In `test_data_integrity.gd` the titan, gunship and veteran tests go; tag chains, flying and inheritance are covered by `test_tag_registry.gd`, `test_unit_type_compiler.gd` and the Magi Synesis test.
- [ ] `grep` for the five ids outside tests' own fixtures and old plans: nothing left. Commit.

### Task 3: Unit power and guard armies

**Files:** the sim and tool parts of the table above, `data/units/unit_power.json`; `adventure_content.gd` (loads `UnitDef`s, the battle rules and the power table instead of ids), `adventure_rules.gd`, `adventure_map_validator.gd` (unknown unit, more than 7 stacks), `hero_panel.gd` (`ArmyStack.MAX_STACKS`); docs: create `neutrals.md` (Draft: this Design; battles and auto-resolve stay Planned), `items-and-map-sites.md` §5, both overview lists. Tests: `tests/sim/units/test_unit_power_table.gd`, `tests/tools/test_unit_power_formula.gd`, `tests/sim/adventure/test_guard_armies.gd`, `test_adventure_content.gd`, `test_adventure_map_validator.gd`.

- [ ] `test_unit_power_table.gd`: reads a table; a missing unit, an unknown unit, 0, a fraction and broken JSON are each reported by name; the shipped file covers every shipped unit.
- [ ] `test_unit_power_formula.gd`: a made-up unit gives an exact number; crit counts; an attack of 0 gives 1; `test_filling_in_keeps_hand_made_values`; `--all` replaces them. Then run the tool once to write the file.
- [ ] `test_guard_armies.gd`: `test_exact_stacks_win`; `test_same_guard_same_army` (twice, and after saving and loading the map); `test_army_is_worth_its_strength` (powers 8, 10, 26, 41: ±15 % for every 10 from 130 to 1000); `test_every_strength_gets_an_army` (0, 1, 1000000); `test_breakpoints` (499 never two types, 799 never three); `test_shares` (6000 guards of strength 900: 90/7/3 ±2 points); `test_types_differ_and_the_strongest_leads`; `test_seven_types_are_possible` (own rules with 7 units and a row for 7).
- [ ] Content checks: a unit that doesn't compile, no row for one type, a row above 7, weight or count below 1 are reported.
- [ ] Implement; the golden map hashes stay the same. Commit.

### Task 4: Say who guards

**Files:** create `client/adventure/army_text.gd`; modify `match_text.gd`, `map_inspector.gd`, `interaction_context.gd` (word `{army}`), `guard.tres`. Tests: `test_match_text.gd`, `test_map_inspector.gd`, `test_interaction_screens.gd`.

- [ ] Tests: tip "Guard: Assassin x12"; inspector lines "Guard", "Assassin x12", "Strength 300", and on the guarded object and in the crossing "Guarded: Assassin x12 (strength 300)"; window "Aurelia meets Assassin x12 (strength 300)." The strategic view keeps the bare number.
- [ ] Implement, commit.

### Task 5: Guards look like their units

**Files:** create `world/objects/guards_view.gd`, `world/distance_switch.gd`; modify `world_look.gd`, `world_map_view.gd`, `map_object_view.gd`, `world_screen.gd`, `unit_figure.gd`, `model_figure.gd`, `map_marker_theme.tres` (guard height 1.3, like a hero), `tools/match_capture.gd` (state `guards`); docs `world-map-view.md` §1–3. Tests: `tests/client/adventure/world/test_guards_view.gd`, `test_world_map_view.gd`, `test_model_figure.gd`.

**Produces:**
- `UnitFigure.freeze()`: takes the first idle pose and stops animating, so 100 guards cost nothing per frame. A block does nothing.
- `GuardsView.show_guards(map, rules, visuals, ids)`: adds and removes only what changed (it runs at every change of player); `remove(id)`. Each guard is a `UnitView` with a red ring and its leading unit's figure; units larger than one tile are shrunk to 1.4 tiles.
- `DistanceSwitch` (on above one distance, off below a smaller one): taken out of `WorldLook`, used for the strategic look and for "models or blocks" (start value 40).
- `WorldMapView.unit_visuals`, set by `WorldScreen`; null = always blocks.

- [ ] Tests: `test_a_guard_is_its_strongest_unit`; `test_far_away_guards_are_blocks_again` (never both, never neither); `test_a_beaten_guard_disappears`; `test_guards_come_back_after_a_rewind`; `test_unchanged_guards_keep_their_figure`; `test_frozen_figure_holds_the_idle_pose`; `test_a_guard_is_tapped_where_it_stands`.
- [ ] Implement, then measure `four_corners` (near, mid, far, strategic, start of a turn, build time). Over budget: lower the distance first, then drop the weapons' shadows. Report the numbers either way.
- [ ] **Stop: show you pictures** of all four units as guards, beside a hero. Commit.

### Task 6: Finish

- [ ] `docs/art/strategic-map-graphics.md` (measurements), CLAUDE.md (guards, contact rule, `unit()`, the power file and its tool: a new unit needs a power, `data/units` without demo).
- [ ] New test files alone (leaks), `--headless --verbose --quit-after 120` boot, one fresh review of the whole branch, fixes, whole suite. Commit.

## Verification by hand

`godot --path godot_files` → *World map* → Border Duel, seed 1.
1. Tap a guard in the preview: the text names its units.
2. *Play*, walk to a guard near home: it stands there as its unit. After the window closes it is gone and the HUD shows the movement left; one tap walks on.
3. Zoom out slowly: models turn into red blocks, then into the strategic view.
4. Battle sandbox, deployment panel: only the four Empire units can be picked.

## How I would build it

In this session, task by task, with one fresh reviewer at the end, as in milestone 19: Tasks 3 to 5 build on each other's interfaces.
