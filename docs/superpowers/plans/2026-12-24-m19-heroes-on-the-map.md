# M19 Heroes on the Strategic Map: Design and Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn a generated adventure map into a match you can play on one screen: heroes walk, pick up resources, claim mines, meet guards and open windows, with a HUD and turns for every player.

**Architecture:** The match lives in `sim/adventure/` as plain data (`AdventureState` = what is true on the map, `AdventureMatch` = whose turn it is). Every player plays the day on a private copy with an order log; finished turns are compared, merged or rewound. The client gets one new screen that plays back events, as in battle.

**Tech stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1, Compatibility renderer.

**Spec:** the Design section below. Task 1 moves it into `docs/strategic design/` and copies this file to `docs/superpowers/plans/2026-12-24-m19-heroes-on-the-map.md`.

## Context

M16 to M18 built the strategic map, its look and the options, but nothing happens on it: there is no match, no owner, no day. The heroes you see are stand-ins drawn at the start cities. M19 adds the first real play, and with it the systems later milestones (battles from the map, towns, economy, server) plug into.

## Decisions

### Yours (Q&A, 2026-12-24)

| Topic | Decision |
|---|---|
| Turns | Heroes act **at once**. When all players have ended their turn, each sees what the others did |
| Clash | If two players' actions exclude each other, **both of their days are rewound, everybody else's stay**, and turns go one after another until **all** players vote to return |
| Guards | The hero stops and loses the rest of the day's movement, a placeholder battle window opens, the guard is beaten automatically |
| HUD | Layout "Edges" |
| Works for real | Resource pickups, claiming sites, daily income. Everything else opens a placeholder window |
| Players | Hot seat, all players of the map |
| Hero | Own data file that names a commander; the Magi Synesis model until you have one |

### Mine (tell me if any is wrong)

- **60 movement points per day.** Measured on six generated maps: a neighbouring control node costs 35–55 on average, the nearest crossing 41–86, the enemy city 179–303. So a node or a crossing takes about a day, the enemy 3–5 days.
- **Walking over a pickup or a site's entrance takes it.** Windows open only where the walk ends.
- **Far targets are allowed.** The hero walks today's part; next day the rest is shown again and one tap continues.
- **Pickups can be spent at once**, income arrives at day end. (The old rule "not before the next day" made sense only for hidden orders.)
- **The chest** gives its 1000 gold and opens a window saying so. A gold-or-experience choice comes with hero levels.
- **Turn order is always player 1, 2, 3…** Rotating it would give somebody two turns in a row.
- **Placeholder data:** four heroes (Aurelia, Cassian, Theodora, Leontius) on the two existing commanders. Start stock: 2000 gold, 10 metals, 10 materials, 50 food, 50 manpower.
- **Storehouses count** (+25 % income of their territory's sites). Watchtowers can be claimed, but vision does nothing until there is fog.

## Issues to know about

1. **Your turn model replaces the written one.** `map-turns-and-orders.md` (hidden orders, all armies walking in lock-step), two pillars of the overview and CLAUDE.md say otherwise. Task 1 rewrites them. It also makes things simpler: fights between players only ever happen in one-after-another turns.
2. **Rewinding gets expensive once battles are real.** A rewound day would also throw away battles fought that day, and the player would know how they end. No effect in M19. It must be decided before battles are connected.
3. **Entering a territory where another player's hero stands is a clash.** That is your "same territory = contact" rule. It also rewinds the player who only stood there, so it can be used to annoy. The route shows a warning before you order it.
4. **Two heroes who meet only stop.** There is no battle between players yet, so nobody wins, and next day they can walk on.
5. **At most one guard per hero per day**, because a guard ends the movement. `border_duel` has about 48 guards, and 113 of its 143 objects lie behind one. If that feels slow, it is one line to change.
6. **Not in M19:** taking cities and control nodes, armies (their slots are empty), fog (everybody sees the whole map), a save button (the state can be saved and is tested, but has no UI), AI.

## Resources needed from you

Nothing blocks the work. In order of usefulness:

1. **A hero model:** `.glb` with idle and walk or run clips, front facing you, at most 6000 triangles and 1024² textures, fitting one tile. A rider is fine up to 1.8 high.
2. **Hero names and portraits** (square, 256 px or more), or tell me the placeholders may stay.
3. **Icons for the five resources** (square PNG with transparency, 128 px). Until then coloured letters.
4. **Your eye, twice:** I stop and show screenshots after Task 10 (hero, route, flags) and after Task 13 (the whole screen).

---

## Design

### 1. The day

- **Simultaneous** (how a match starts): all players play the same day from the same morning. Nobody sees the others' actions. When the last one ends the turn, the finished turns are compared.
- **No clash:** all turns are applied, the day ends, and every player first sees the others' actions played back.
- **Clash:** the turns of all players involved in any clash are dropped; everybody else's are applied. From now on turns go **one after another**. The clashed players play the same day again in player order, now on the true map.
- **One after another:** each player plays on the true map after the one before. Any player may vote for simultaneous turns and take the vote back. When all have voted, the next day is simultaneous and the votes are cleared.
- **Day end:** income (per player, in player order), then all heroes get their full movement, then the next day starts.

**What is a clash.** Two players clash when
- both took the same pickup, claimed the same site or beat the same guard, or
- a hero of one **entered** a territory that a hero of the other stood in, walked through or entered that day (the morning position counts).

Two heroes who start the day in the same territory and stay there don't clash. Every pair of players is checked, so the result never depends on who finished first.

### 2. Movement and contact

- A step costs 2 (straight) or 3 (diagonal) times the entered tile's terrain cost. A path may not cost more than the movement left.
- Order within a step: move, contact, visit.
- **Guard:** contact on its tile and the 8 around it. The hero stops, its movement drops to 0, the guard is beaten, then the hero visits the tile it stands on.
- **Another player's hero:** contact on entering its territory. The hero stops, its movement drops to 0, no visit. Its tile can't be entered.
- **Own heroes** may walk through each other but never stop on the same tile. A hero that contact would stop there stops on the last free tile before it.

### 3. Visits

| Thing | Passing over it | Ending the walk on it |
|---|---|---|
| Resource pile | taken | taken |
| Treasure chest | 1000 gold, gone | the same, plus its window |
| Site, watchtower, storehouse not yours | becomes yours | becomes yours |
| City, control node, market, mercenary camp, training ground | nothing | placeholder window |

Tapping the object a hero is standing at opens its window again.

### 4. Controls

Tap a hero to select it. Tap a place or object: the route appears, with today's part, later days and stops for fights in different colours, and a tip ("Gold mine · 2 days"). Tap it again, or press *Move*, to walk. Taps do nothing while something is moving or a window is open.

### 5. HUD (820×460 canvas units and up)

```
+--------------------------------------------------+
| Gold 500 Metals 5 Mater. 5 Food 20 Men 10  P1 Day 3|
|[H1]                                    [Minimap ]|
|[+ ]               M A P                [Kingdom ]|
|[+ ]                                    [Menu    ]|
|+------------------------------------+ [Vote ]    |
|| Aurelia  Lv 1   Move 42/60  [Move] | +---------+|
|| [army][    ][    ][    ][    ][  ] | | END TURN||
|+------------------------------------+ +---------+|
+--------------------------------------------------+
```

Placeholders: minimap, Kingdom, level, seven army slots, the two extra hero slots. *Vote* appears only when turns go one after another. *Menu* holds the display options and *Leave match*, which asks first because nothing is saved.

### 6. How it fits together

| Part | Job |
|---|---|
| `HeroDef` (data) | `id`, `display_name`, `faction`, `commander: CommanderDef`, `movement` |
| `AdventureState` | True or private map state: day, players' stocks, heroes, owners, taken objects, beaten guards. Holds the map but never changes it. `copy()` goes through `to_dict`, so a forgotten field shows at once |
| `AdventureMatch` | The true state, turn mode, open turns, votes, news per player, order log |
| `PlayerTurn` | One player's day: private state, accepted orders, events |
| `AdventureEngine` | The only entry: `submit(match, order)`. Runs the order on the private copy; on the last *End turn* compares, merges or rewinds |
| `AdventureOrderHandler` | One per order type that changes the map (`validate`, `apply`). M19 has `MoveHeroHandler`; build, recruit and trade come here later |
| `ContactRule` | Who a step meets. Used by the handler and the route planner, so the preview can't disagree with the result |
| `NeutralBattle` | What happens at a guard. M19: `AutoWinBattle`. The real battle replaces this class |
| `VisitEffect.apply` | The effect's own rule, data and evaluator in one, like abilities. A new effect is one class |
| `DayEndStep` | `IncomeStep`, `RefillMovementStep`; upkeep and growth come here later |

**Extracted so that nothing is written twice:** `SimEvent` / `SimOrder` (from the battle bases), `EventPlayer` (was `BattleEventPlayer`), `PathWalk` (from `MoveAnimation`), `WorldScreen` (camera, map and taps, from `MapPreview`), `ModalPanel` (from `OptionsPanel`), `TouchButton.make` (from four HUD files).
**Reused as they are:** `TileSearch`, `GridMath`, `JsonReader`, `SimTypeCodec`, `OrderResult.Code`, `UnitView`, `ModelFigure`, `UnitVisualDef`, `SidePalette`, `CameraRig`, `TapDetector`, `PointerTooltip`, `RejectionText`, `MapTokenMeshes`, `HudColumn` style, `MapInspector`.

---

## Global Constraints

- `sim/`: integers only, no Nodes, fixed iteration order (sorted ids), expected failures as values, never `push_error`. The client changes nothing itself: it submits orders and plays events.
- No randomness is needed in M19. Don't add a generator.
- Touch controls ≥ 52 units, no keyboard focus in the HUD, nothing works by hover only. Everything fits 820×460 without overlap.
- Budget (UHD 630, 1280×720, `four_corners`): 3D look ≤ 16.6 ms, ≤ 200 draw calls, ≤ 250k triangles; strategic ≤ 8 ms, ≤ 60 draw calls. No second full-screen overlay: routes and flags are MultiMeshes.
- Leak traps (CLAUDE.md): no own `class_name` inside instance methods; bare `new()` in static constructors; untyped `Array` of sim objects in Node scripts; data defs (`VisitEffect`) take `RefCounted` and cast in the leaves.
- Every order and event type is registered in its codec; `test_adventure_codecs.gd` finds every subclass, like `test_codecs.gd`.
- Run `& $g --headless --path godot_files --import` after new `class_name` scripts or assets.
- Branch `m19-heroes`, commits `m19: <summary>`, by path.
- **Cycle for every task:** write the listed tests → run `-gselect=<file>`, see them fail → implement → pass → full suite as two halves side by side (`-gdir=res://tests/sim`, `-gdir=res://tests/client,res://tests/tools`; check the test counts and that nothing "leaked") → commit. Looks are judged by screenshots instead.

## Review Focus

1. **Tapping or pressing End turn while a hero walks, news plays or a window is open:** ignored. `test_input_is_ignored_while_busy` (Task 13).
2. **Leaving the match in the middle of a walk:** no error. `test_leaving_while_walking_is_safe` (Task 13).
3. **A guard stops a hero on a tile where another own hero stands:** it stops one tile earlier. `test_stops_before_an_own_hero` (Task 5).
4. **One player clashes with two others, a fourth with nobody:** three are rewound, one stays. `test_clash_chain_rewinds_everyone_in_it` (Task 7).
5. **A map without start positions, or with one:** *Play* is disabled without any; one player gets day after day. `test_play_needs_a_start` (Task 13), `test_single_player_day_follows_day` (Task 7).

## File Structure

```
sim/core/                sim_event.gd, sim_order.gd
sim/data/adventure/      hero_def.gd, match_start_def.gd
sim/adventure/
  match/   adventure_state.gd, adventure_player.gd, adventure_hero.gd, adventure_map_index.gd, start_places.gd,
           adventure_match.gd, player_turn.gd, adventure_match_factory.gd, adventure_engine.gd,
           adventure_services.gd, turn_clash.gd, clash_finder.gd,
           day_end_step.gd, income_step.gd, refill_movement_step.gd
  orders/  adventure_order.gd, move_hero_order.gd, end_day_order.gd, vote_order.gd, adventure_order_codec.gd,
           adventure_order_result.gd, adventure_order_handler.gd, move_hero_handler.gd
  events/  adventure_event.gd, adventure_event_codec.gd, one file per event
  contact/ contact_rule.gd, guard_contact.gd, hero_contact.gd, neutral_battle.gd, auto_win_battle.gd
  visits/  visit_service.gd, visit_context.gd
  travel/  route_planner.gd, hero_route.gd
data/adventure/          heroes/{aurelia,cassian,theodora,leontius}.tres, match_start.tres
client/events/           event_player.gd, event_grouping.gd (moved from client/battle/)
client/ui/               modal_panel.gd, touch_button.gd
client/units/animations/ path_walk.gd
client/adventure/
  world_screen.gd
  world/objects/map_places.gd
  heroes/  heroes_view.gd, hero_visual_def.gd, hero_visual_catalog.gd, visuals/<hero id>.tres
  match/   match_screen.gd + .tscn, hero_controller.gd, hot_seat.gd, handover_panel.gd, route_view.gd,
           owner_flags_view.gd
           hud/  match_hud.gd, resource_bar.gd, hero_list.gd, hero_panel.gd, side_menu.gd
  screens/ interaction_screen.gd, placeholder_screen.gd, interaction_context.gd, interaction_screens.gd,
           interaction_screen_def.gd, defs/<screen id>.tres
tests/helpers/match_fixtures.gd
tools/match_capture.gd, tools/render_cost.gd
```

---

### Task 1: Branch and design docs

**Files:** modify in `docs/strategic design/`: `map-turns-and-orders.md`, `strategic-overview.md`, `adventure-map.md`, `items-and-map-sites.md`, `world-map-view.md`, `README.md`; create `heroes.md` there and `docs/ui/match-screen.md`; modify `docs/README.md`, `CLAUDE.md` (*Game structure*, *Multiplayer model*).

- [ ] Create the branch and copy this plan.
- [ ] `map-turns-and-orders.md`: §1–§6 and the worked example become Design §1 and §2. Order sets, lock-step steps, territory swapping and joining a battle are removed. New open questions: battles in a rewound day (issue 2), the vote's look on a server.
- [ ] `strategic-overview.md`: pillar 5 ("the order in which players finish never matters" stays true), glossary *Day* and *Contact*, §4 match flow, §7. `items-and-map-sites.md`: Design §3. `heroes.md` (Draft): the hero file, movement, slots; levels, talents and equipment stay Planned. `match-screen.md`: Design §4 and §5.
- [ ] CLAUDE.md: turns are simultaneous on private copies with clash and rewind, not WEGO; players must not see other players' **unfinished** turns.
- [ ] Commit.

### Task 2: Shared event and order bases

**Files:** create `sim/core/sim_event.gd`, `sim/core/sim_order.gd`; modify `sim/events/battle_event.gd`, `sim/orders/battle_order.gd`; move and rename `client/battle/battle_event_player.gd` → `client/events/event_player.gd` (`EventPlayer`), `event_grouping.gd` beside it, and update their users (14 files). Test: `tests/client/events/test_event_player.gd`; `test_codecs.gd` must pass unchanged.

**Produces:**
- `SimEvent`: `event_type() -> StringName`, `version() -> int`, `to_dict() -> Dictionary` (payload, `type`, `v`), `_payload()`. `SimOrder`: the same with `order_type()`.
- `BattleEvent` keeps `VERSION`, `cause`, `depth` and its role accessors; its dictionaries don't change.
- `EventPlayer.play(events: Array) -> void`, `register(type, handler)`, `group_with(grouping)`; `EventGrouping.lanes(events: Array, index: int) -> Array`.

- [ ] Tests: `test_plays_any_sim_event_in_order` (two event families in one list), `test_unknown_events_are_skipped`.
- [ ] Move the shared methods up; the subclasses stay untouched. Commit.

### Task 3: Hero data

**Files:** create `sim/data/adventure/hero_def.gd`, `match_start_def.gd`, the four heroes, `match_start.tres`; modify `adventure_content.gd`, `adventure_rules.gd`. Test: `tests/sim/adventure/test_hero_data.gd`, `test_adventure_content.gd`.

**Produces:** `HeroDef.validate() -> PackedStringArray`; `AdventureRules.hero(id) -> HeroDef`, `hero_ids()`, `match_start: MatchStartDef` (`resources: Dictionary[StringName, int]`, `heroes: Array[StringName]`, `hero_for(player: int) -> StringName`, repeating when there are more players than heroes).

- [ ] Tests: `test_shipped_heroes` (4 heroes, movement 60, every commander compiles through `RulesData.commander_types`), `test_hero_problems_are_reported` (no id, no commander, movement 0), `test_match_start_names_known_content` (unknown hero, unknown resource, negative amount), `test_hero_for_repeats` (`hero_for(5) == hero_for(1)`).
- [ ] Implement, commit.

### Task 4: Match state

**Files:** create `match/adventure_state.gd`, `adventure_player.gd`, `adventure_hero.gd`, `adventure_map_index.gd`, `start_places.gd`, `adventure_match_factory.gd`, `tests/helpers/match_fixtures.gd`; modify `adventure_travel.gd`, `world_measurer.gd` (its `start_cells` moves to `StartPlaces.cells`), `crossing_check.gd`, `map_object_view.gd`, `tools/map_preview_capture.gd`. Test: `tests/sim/adventure/match/test_adventure_state.gd`.

**Produces:**
- `AdventureMapIndex.of(map, rules)`: `step_cost(from, to) -> int` (0 = blocked), `visited_at(cell) -> PackedInt32Array` (object ids by visit tile), `object(id)`, `guard(id)`, `guards_near(cell) -> PackedInt32Array`. Built once per match, shared by all copies.
- `AdventureState`: `map`, `rules`, `index`, `day`; `player(id)`, `player_ids()`, `hero(id)`, `sorted_heroes()`, `heroes_of(player)`, `hero_at(cell)`, `owner_of(object_id)` (0 = nobody), `set_owner`, `is_taken` / `take`, `is_beaten` / `beat`, `living_guards()`, `copy()`, `to_dict()`, `static from_dict(data, index) -> SimResult`.
- `AdventurePlayer`: `id`, `amount(resource)`, `gain(resource, amount)`. `AdventureHero`: `id`, `player`, `def_id`, `cell`, `moves`, `max_moves()` (the one place that will later read a stat block).
- `AdventureMatchFactory.new_state(map, rules) -> SimResult` with an `AdventureState`: player ids = start slots, hero ids 1, 2, … in player order, start cities belong to their players; fails without start positions.
- `AdventureTravel.enter_costs(map, rules, guards: Array[AdventureGuard] = [], zone_factor := TileSearch.BLOCKED)`: multiplies the cost of every tile next to these guards, once per tile. Replaces the `avoid_guards` flag.
- `MatchFixtures.three_homes(rules) -> AdventureMapDef`, checked with the validator (territories A = columns 1–7, B = 8–15, C = 16–25, D = 26–32; regions `west` "A" start 1, `middle` "BC" start 2, `east` "D" start 3):

```
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^   1 control node (2,2)     start of player 1 (2,4)
^......^.....g$..........^.......^   2 control node (11,2)
^.NN...^...NN.....NNNNN..^..NN...^   3 city (18,2)            start of player 2 (20,7)
^.NN...xx..NN.....NNNNN.xxx.NN...^   4 control node (28,2)    start of player 3 (28,4)
^.e..$.xx$.e......NNNNN.xxx.e.$..^   5 pile_gold (5,4)        6 pile_metals (9,4)
^......xx.........NNNNN.xxx......^   7 gold_mine (10,6), visit tile (11,7)
^..$$..^..$$......NNNNN..^.......^   8 treasure_chest (14,1)  9 pile_gold (30,4)
^..$$..^...v........e....^.......^   10 market (3,6), visit tile (3,8)
^..v...^.................^.......^   11 guard (13,1), strength 300, guards object 8
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^   crossings A-B Rect2i(7,3,2,3) centre (7,4), C-D Rect2i(24,3,3,3) centre (25,4)
```

- [ ] Tests: `test_fixture_is_a_valid_map`; `test_new_match` (heroes at (2,4), (20,7), (28,4) with 60 moves, stocks of `match_start`, `owner_of(3) == 2`); `test_no_start_positions_is_an_error`; `test_copy_is_independent` (change every field of the copy, the original's `to_dict()` is unchanged); `test_state_survives_json`; `test_broken_state_is_reported` (unknown hero, owner of a missing object); `test_index_finds_visit_tiles_and_guards` (`visited_at((11,7)) == [7]`, `guards_near((12,2)) == [11]`, `guards_near((12,3)) == []`); `test_zone_factor` (factor 100 on (12,2)…, only once where two guards overlap).
- [ ] Implement, commit.

### Task 5: Moving a hero

**Files:** create `orders/` (without the vote and end-day orders), `events/` (`hero_moved`, `guard_met`, `guard_beaten`, `heroes_met`), `contact/`; modify `order_result.gd` (codes `UNKNOWN_HERO = 27`, `NOT_YOUR_HERO = 28`, `NOT_YOUR_TURN = 29`, `TILE_TAKEN = 30`) and `rejection_text.gd` ("Not your hero", "Not your turn", "Another hero stands there"). Tests: `tests/sim/adventure/orders/test_move_hero.gd`, `test_adventure_codecs.gd`.

**Produces:**
- `AdventureOrder` (`player: int`), `MoveHeroOrder.new(player, hero_id, path)` (path without the start tile, like `MoveOrder`), `AdventureOrderResult` (`code`, `message`, `events: Array[AdventureEvent]`).
- `AdventureOrderHandler`: `validate(state, order) -> AdventureOrderResult`, `apply(state, order) -> Array[AdventureEvent]`. `MoveHeroHandler.new(contacts: Array[ContactRule], visits: VisitService)`; `visits` may be null until Task 6.
- `ContactRule`: `met(state, hero, from, to) -> PackedInt32Array` (pure), `resolve(state, hero, ids) -> Array[AdventureEvent]`, `allows_visit() -> bool`. `NeutralBattle.fight(state, hero, guard) -> Array[AdventureEvent]`.
- `AdventureEvent.used_id() -> int`: the object or guard only one player can have used, 0 for none (ids are unique across both).

- [ ] Tests, all on `three_homes`:
  - `test_walks_and_pays`: hero 1 along row 4 to (5,4): `moves == 48`, one `hero_moved` with the whole path.
  - `test_rejections`: unknown hero, player 2 moving hero 1, empty path, a jump, into the wall (7,2), a path costing 64, ending on an own hero's tile. Each has its code and leaves `to_dict()` unchanged.
  - `test_guard_stops_and_is_beaten`: path (3..8,4), (9,3), (10,2), (11,1), (12,1), (13,1) (cost 50): stops at (12,1), `moves == 0`, events `hero_moved`, `guard_met` 11, `guard_beaten` 11.
  - `test_beaten_guard_no_longer_stops`.
  - `test_entering_a_hostile_territory_stops`: hero 2 stands at (11,7); hero 1 walks row 4 and stops at (8,4) with `heroes_met`.
  - `test_moving_inside_a_shared_territory_is_free`; `test_hostile_hero_blocks_its_tile`.
  - `test_own_heroes_pass_each_other`; `test_stops_before_an_own_hero` (an own hero stands on (8,4), a hostile one in B: hero 1 stops at (7,4)).
  - `test_every_order_and_event_is_registered`, `test_round_trips`.
- [ ] Implement, commit.

### Task 6: Visits, claims, income

**Files:** create `visits/`, `events/` (`object_taken`, `resource_gained`, `site_claimed`, `screen_opened`, `income_paid`), `match/day_end_step.gd`, `income_step.gd`, `refill_movement_step.gd`; modify `sim/data/adventure/effects/{visit_effect,grant_resource_effect,open_screen_effect}.gd`, `data/adventure/objects/treasure_chest.tres` (adds `OpenScreenEffect` `chest`). Tests: `tests/sim/adventure/visits/test_visits.gd`, `match/test_day_end.gd`.

**Produces:**
- `VisitService.arrive(state, hero, walk_ended: bool) -> Array[AdventureEvent]`: per object at the hero's tile, by id: claim (`is_claimable()` and not already the player's), then `on_visit`, then taken if `CONSUMED`.
- `VisitEffect.apply(context: RefCounted) -> void`. The default opens the placeholder window named after the object, so training grounds need no rule yet. `VisitContext`: `gain(resource, amount)`, `open_screen(screen)` (ignored unless the walk ended), `events`.
- `DayEndStep.run(state) -> Array[AdventureEvent]`. Income of a site = amount × (100 + the owner's bonuses in that territory) / 100.

- [ ] Tests:
  - `test_pile_is_taken_in_passing`: hero 1 to (6,4): +500 gold, object 5 taken; events `hero_moved` to (5,4), `resource_gained`, `object_taken`, `hero_moved` to (6,4).
  - `test_taken_pile_gives_nothing_again`.
  - `test_claiming`: at (11,7) `owner_of(7) == 1`; a second visit gives no event; player 2 can take it over.
  - `test_windows_only_where_the_walk_ends`: over (3,8) nothing, ending there `screen_opened` `market`.
  - `test_chest_gives_gold_and_a_window`; `test_training_ground_opens_a_placeholder` (no experience, not used up).
  - `test_visit_after_beating_a_guard`: a path that ends on (14,1) from (15,2) beats the guard and takes the chest in one step.
  - `test_income`: mine 500; with an own storehouse in the territory 625, with somebody else's 500. `test_heroes_are_refilled`.
- [ ] Implement, commit.

### Task 7: Turns, clash, rewind, vote

**Files:** create `match/adventure_match.gd`, `player_turn.gd`, `turn_clash.gd`, `clash_finder.gd`, `adventure_engine.gd`, `adventure_services.gd`, `orders/end_day_order.gd`, `orders/vote_order.gd`, `events/` (`day_started`, `turn_mode_changed`, `turns_clashed`, `vote_cast`). Tests: `match/test_clash_finder.gd`, `test_adventure_engine.gd`, `test_match_replay.gd`.

**Produces:**
- `AdventureServices.create_default(rules)`: `engine`, `planner` (Task 8), `visits`, `contacts`.
- `AdventureMatch.new(state)`: `state` (the truth), `mode` (`SIMULTANEOUS`, `SEQUENTIAL`), `groups: Array[PackedInt32Array]` (who still plays this day; the first group is open), `turns: Dictionary[int, PlayerTurn]`, `votes`, `log`, `to_dict()`, `static from_dict(data, map, rules) -> SimResult`.
- `AdventureEngine`: `start(match)`, `validate(match, order)`, `submit(match, order) -> AdventureOrderResult`, `open_players(match) -> PackedInt32Array`, `view_of(match, player) -> AdventureState` (the private copy during the turn, else the truth), `take_news(match, player) -> Array`.
- `ClashFinder.find(turns: Array[PlayerTurn]) -> Array[TurnClash]` (`a < b`, `kind` `USED` or `TERRITORY`, `id`); at most one per pair, `USED` first.

One routine closes a group, whatever the mode: find clashes → apply the logs of the others to the truth in player order → give their events to everybody else as news → on a clash switch the mode and put the clashed players in front as groups of one → no group left: day end, next day. A single-player group can't clash, so one-after-another turns need no code of their own.

- [ ] Tests:
  - `test_others_are_invisible_until_all_have_ended`: player 1 takes pile 5; `view_of(2)` and the truth still have it.
  - `test_day_without_clash`: 1 takes 5, 3 takes 9: day 2, both gone, both paid, `take_news(2)` holds both players' events and `day_started`, a second call is empty.
  - `test_same_mine_rewinds_both`: 1 and 2 claim mine 7 (cost 42 and 36), 3 takes pile 9. After the last end: `mode == SEQUENTIAL`, nobody owns 7, 9 is taken, `open_players == [1]`, heroes 1 and 2 are back home with 60 moves, still day 1. Player 1 claims it again and ends; player 2 then stops at (15,7) with `heroes_met`.
  - `test_clash_does_not_depend_on_who_ends_first`: all 6 orders of ending give the same `to_dict()` (without the log).
  - `test_entering_and_passing_count`, `test_morning_position_counts`, `test_staying_in_a_shared_territory_is_no_clash`.
  - `test_clash_chain_rewinds_everyone_in_it`: 1–2 and 2–3 clash, a fourth player doesn't (hand-made `PlayerTurn`s).
  - `test_vote_needs_everybody`: 2 of 3 is not enough; a withdrawn vote doesn't count; with 3 of 3 the next day is simultaneous and the votes are empty. A vote during simultaneous turns is rejected (`UNSUPPORTED_ORDER`).
  - `test_orders_out_of_turn`: `NOT_YOUR_TURN` after ending, and for a player whose group isn't open.
  - `test_single_player_day_follows_day`.
  - `test_replaying_the_log_gives_the_same_match`: a scripted 3-day match with a clash, `to_dict()` equal; `test_match_survives_json_mid_turn`.
- [ ] Implement, commit.

### Task 8: Route planner

**Files:** create `travel/route_planner.gd`, `travel/hero_route.gd`. Test: `tests/sim/adventure/test_route_planner.gd`.

**Produces:** `RoutePlanner.new(contacts).plan(state, hero, target: Vector2i) -> HeroRoute` (null = no way). `HeroRoute`: `path`, `day_of_step: PackedInt32Array` (0 = today), `stops: Dictionary[int, ContactRule]` (step → who stops it), `today() -> Array[Vector2i]`, `days() -> int`.

One `TileSearch` with guard zones at factor 100: a safe way wins unless there is none. Then walk the path with the same `ContactRule`s and movement rules as the handler: a step that doesn't fit, or any step after a stop, belongs to the next day. Each guard stops only once.

- [ ] Tests: `test_route_within_a_day` ((2,4) → (11,7): 9 steps, 1 day); `test_long_routes_split_into_days` (with only hero 1 on the map, (2,4) → (30,4): cost 124, 3 days, no day over 60); `test_hostile_territory_ends_the_day` (all heroes there, same target: stops on the first tile of C and of D); `test_goes_around_guards` (→ (15,1): no stop); `test_guarded_target_shows_the_fight` (→ (14,1): exactly one stop, on the last step); `test_no_way` (a mountain tile, an occupied tile); `test_today_is_what_the_hero_really_walks`: for 200 targets on `border_duel` seed 1, submitting `today()` is accepted and ends on its last tile.
- [ ] Implement, commit.

### Task 9: The world on two screens

**Files:** create `client/adventure/world_screen.gd`, `world/objects/map_places.gd`; modify `map_preview.gd` (extends `WorldScreen`), `world_map_view.gd`, `map_object_view.gd`, `world_picker.gd`. Tests: `tests/client/adventure/world/test_map_places.gd`, `test_map_objects.gd`, `test_world_picker.gd`; `test_map_preview.gd` passes with its node paths unchanged.

**Produces:**
- `MapPlaces`: `static of_map(map, rules)` (with stand-in heroes, for the preview), `static of_state(state)` (without taken objects and beaten guards), `keys()`, `areas(key) -> Array[Rect2i]`, `ids(key)`, `remove(id) -> StringName` (its key). Replaces `MapObjectView.footprints`.
- `WorldMapView.build(map, rules, places)`, `remove_place(id)` (rebuilds only that kind), `show_heroes(cells: Array[Vector2i])` (tappable, drawn by somebody else).
- `WorldScreen` (Node3D): rig, `WorldMapView`, taps; signal `tapped(cell: Vector2i, at: Vector2)`; `look_at_cell(cell)` glides only if the cell is off screen.

- [ ] Tests: `test_state_places_leave_out_what_is_gone`; `test_removing_a_place_touches_only_its_kind` (the other kinds keep their nodes; the last one of a kind leaves none); `test_a_removed_object_can_not_be_tapped`; `test_a_moved_hero_is_tapped_where_it_stands`.
- [ ] Implement, commit.

### Task 10: Heroes, routes and flags on the map

**Files:** create `client/adventure/heroes/`, `match/route_view.gd`, `match/owner_flags_view.gd`, `client/units/animations/path_walk.gd`; modify `move_animation.gd`, `figure_factory.gd`, `world-map-view.md`. Tests: `tests/client/adventure/heroes/test_heroes_view.gd`, `test_hero_visuals.gd`, `match/test_route_view.gd`, `test_owner_flags.gd`.

**Produces:**
- `HeroVisualDef`: `hero_id`, `figure: UnitVisualDef`, `portrait: Texture2D`. The shipped ones point at `magi_synesis.tres`, so no clips are copied.
- `FigureFactory.figure(visual: UnitVisualDef, size: int, color: Color, lift := 0.0) -> UnitFigure` (static; `make` uses it).
- `PathWalk.run(view: UnitView, from, path, place: Callable, step_seconds) -> void` (coroutine), used by `MoveAnimation` and `HeroesView`.
- `HeroesView`: `build(state, palette)`, `view(hero_id)`, `select(hero_id)`, `set_strategic(on)` (a token in the player's colour), `register_animations(player: EventPlayer)`. `RouteView.show_route(route)` / `clear()`: one MultiMesh per kind (today, later, stop, target). `OwnerFlagsView.build(state, palette)` / `set_owner(object_id, player)`.

- [ ] Tests: `test_every_hero_has_a_visual`; `test_heroes_stand_and_face` (ring in the player's colour, on the cell's middle); `test_walk_ends_on_the_last_tile_and_stops_running`; `test_unknown_hero_visual_is_a_block`; `test_route_kinds` (counts of today, later and stop markers); `test_flags_follow_claims`; `test_strategic_look_shows_tokens`.
- [ ] Implement. **Stop: show pictures** (hero standing and running, a 3-day route with a fight, flags, strategic look). Commit.

### Task 11: Windows

**Files:** create `client/ui/modal_panel.gd`, `client/ui/touch_button.gd`, `client/adventure/screens/`; modify `options_panel.gd`, `map_preview_hud.gd`, `sandbox_hud.gd`, `deployment_panel.gd` (use `TouchButton.make`). Tests: `tests/client/ui/test_modal_panel.gd`, `tests/client/adventure/screens/test_interaction_screens.gd`; `test_options_panel.gd` stays green.

**Produces:**
- `ModalPanel` (CanvasLayer): dims and blocks what is behind it (wheel included), title, `body: Container`, Close and Esc, signal `closed`; `static ask(parent: Node, text: String, yes: String) -> ModalPanel` with signal `confirmed`.
- `InteractionScreenDef`: `id`, `title`, `text`, `scene: PackedScene` (null = placeholder). `InteractionScreens.open(parent: Node, screen: StringName, context: InteractionContext) -> InteractionScreen`; an unknown id gets the placeholder with the object's name.
- `InteractionScreen extends ModalPanel`: `setup(def, context)`. `InteractionContext`: `state`, `player`, `hero_id`, `object_id`, `guard_id`, `gained: Dictionary[StringName, int]`.

Defs: `city`, `control_node`, `market`, `mercenary_camp`, `training_ground`, `chest` ("You found 1000 gold."), `guard` ("Battles come later: your army wins against strength 300."), `heroes_met`, `kingdom`.

- [ ] Tests: `test_every_screen_in_the_data_has_a_def` (all `OpenScreenEffect`s, plus the four opened by code); `test_unknown_screen_gets_the_placeholder`; `test_taps_and_wheel_stay_in_the_window`; `test_a_real_scene_replaces_the_placeholder`; `test_fits_the_smallest_canvas`.
- [ ] Implement, commit.

### Task 12: HUD

**Files:** create `client/adventure/match/hud/`. Test: `tests/client/adventure/match/test_match_hud.gd`.

**Produces:** `MatchHud` (CanvasLayer): signals `hero_pressed(hero_id)`, `move_pressed`, `end_turn_pressed`, `vote_toggled(wants)`, `kingdom_pressed`, `options_pressed`, `leave_pressed`; `show_player(match, state, player, color)`, `show_hero(state, hero_id)`, `show_route(route)` (null = none), `set_busy(on)`, `tip(text, at)`, `register_animations(player: EventPlayer)` (stock and movement count along with the events). Empty areas let taps through.

- [ ] Tests: `test_nothing_overlaps` at 820×460, 1152×648 and 1560×720; `test_buttons_are_touch_sized`; `test_stock_counts_with_events`; `test_vote_only_when_turns_go_one_after_another`; `test_move_button_needs_a_route`; `test_empty_space_lets_taps_through`; `test_busy_disables_the_buttons`; `test_unknown_resources_still_show` (a resource without an icon gets its first letter).
- [ ] Implement, commit.

### Task 13: The match screen

**Files:** create `match_screen.gd` + `.tscn`, `hero_controller.gd`, `hot_seat.gd`, `handover_panel.gd`; modify `map_preview.gd`, `map_preview_hud.gd` (button *Play*, disabled without start positions). Tests: `tests/client/adventure/match/test_match_screen.gd`, `test_hot_seat.gd`, `test_map_preview.gd` (one control more).

**Produces:**
- `MatchScreen extends WorldScreen`: `static create(map, rules) -> MatchScreen`; composition root only. The preview changes to it with `SceneTree.change_scene_to_node` (checked: exists in 4.7.2).
- `HeroController`: taps → select, plan, order; remembers one target per hero and offers it again next day.
- `HotSeat`: curtain "Player 2" (opaque) → the map as this player last saw it → news played back, a tap skips it → the player's turn. After a clash the curtain says who clashed over what, that the day starts again, and that turns now go one after another. It ends by rebuilding the views from the state, so picture and state can't drift apart.

- [ ] Tests:
  - `test_play_opens_the_match`, `test_play_needs_a_start`.
  - `test_tap_twice_to_walk`: tap (5,4): route shown, nothing moved; tap again: hero there, 500 gold more, the pile gone from the map.
  - `test_tapping_a_mine_goes_to_its_entrance`; `test_no_way_shows_a_tip`; `test_warning_before_entering_a_hostile_territory`.
  - `test_far_route_is_offered_again_next_day`.
  - `test_reopen_the_window_where_the_hero_stands`.
  - `test_input_is_ignored_while_busy`; `test_leaving_while_walking_is_safe`; `test_leaving_asks_first`.
  - `test_hot_seat_day`: 3 players end; player 1's curtain, then the others' moves, day 2.
  - `test_curtain_hides_the_map`; `test_clash_on_screen` (same mine: message, heroes back, player 1 first, *Vote* visible).
- [ ] Implement. **Stop: show pictures** of the whole screen at 1280×720, 1560×720 and UI 140 %. Commit.

### Task 14: Measure, document, review

**Files:** create `tools/render_cost.gd` (from `map_preview_capture.gd`, which then uses it), `tools/match_capture.gd` (`--capture --template --seed --states=start,route,walk,window,curtain,strategic --window --ui`); modify the docs of Task 1 (status), `CLAUDE.md`, `docs/art/unit-models.md` (hero models).

- [ ] Measure `four_corners` against the budget in every state. Over budget: fix it before going on, and report the numbers either way.
- [ ] CLAUDE.md: status, "Adventure map: how it fits together" (state, engine, handlers, contact, visits, day end, screens), the new commands. `BattleEventPlayer` → `EventPlayer` everywhere.
- [ ] Review the whole branch (superpowers:requesting-code-review), fix what it finds, run the full suite and the leak checks again. Commit.

---

## Verification

- **Tests:** `--import`, then both halves of the suite side by side; compare the test counts with `main`. New files also alone with `-gselect` (leaks can show only there). `--headless --verbose --quit-after 120` shows no leak warnings.
- **By hand:** `godot --path godot_files` → *World map* → Generate `border_duel` seed 1 → *Play*.
  1. Take a pile, claim a site, walk into a guard, open the market and close its window.
  2. End both turns: the other player's walk is played back, and income is paid.
  3. Send both heroes to the same place: the clash message appears, both are back home, turns go one after another. Vote with both players: the next day is simultaneous again.
  4. The same with touch-sized UI (Options, 150 %) and in a 1560×720 window.
- **Numbers:** `match_capture.gd` prints draw calls, triangles and frame times for each state.

## How I would build it

One session, task by task, with one fresh reviewer over the whole branch at the end. The tasks build on each other's interfaces, so a new agent per task would mostly re-read the same code. If you want an independent review after every task instead, say so (subagent-driven: more thorough, clearly more expensive).
