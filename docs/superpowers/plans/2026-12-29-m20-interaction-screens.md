# M20 Interaction Screens: Design and Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (or superpowers:subagent-driven-development) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Windows on the adventure map do real things: trade at a market, hire at a mercenary camp, choose what a chest gives, and learn a talent when a hero levels up.

**Architecture:** A window never changes anything itself. It gives an *order* through `AdventureEngine`, like a walk, and the screen follows the events. What a place offers is a pure function of the state, asked by the order's rule, the window and later the AI. Heroes get an army, experience, talents and stats, reusing the battle's stat system.

**Tech stack:** Godot 4.7.2, GDScript (static typing), GUT 9.7.1, Compatibility renderer.

**Spec:** the Design section. Task 1 moves it into the docs and copies this file to `docs/superpowers/plans/2026-12-29-m20-interaction-screens.md`.

## Context

M19 made the map playable, but every window is a placeholder text. Three of the four screens you want also need rules that don't exist: heroes have no army (seven empty slots), no experience, no level. The specs for economy, armies and talents are still "Planned". So M20 builds the rules and the screens together, and each later screen (city, control node, kingdom) gets its base from here.

## Decisions

### Yours (Q&A, 2026-12-29)

| Topic | Decision |
|---|---|
| Talents | HoMM5-like skills (ranks I–III) and perks; a level-up offers up to 4: two that build on what the hero has, two new |
| Talent content | I write placeholders that work on the map today; no battle talents yet |
| Hiring | Only at mercenary camps. **Any other dwelling is a claimed building that adds growth to its owner's nearest city** |
| Camp stock | 2 random unit types, a new offer every 7 days |
| Camp price | Gold only, in a JSON file you balance by hand (start: unit power × 10) |
| Market | Everything but manpower, in any direction; the market keeps half |
| Experience | Chests, training grounds and beaten guards |

### Mine (tell me if any is wrong)

- **Growth dwellings are written into the docs, not built.** Cities can't recruit yet, so a bonus to their growth would do nothing. Rule for a tie: the city with the lower id.
- **A chest waits for the choice.** Walking over it no longer takes 1000 gold; it opens only where the walk ends, like a market. *Later* leaves it there, and another player may take it.
- **A level-up can be postponed.** The hero's level button turns into *Level up!* and stays. The offer never changes meanwhile, so waiting gains nothing, and a day can always end.
- **Experience:** chest 500 (or 1000 gold), training ground 500 once per hero, a guard gives its strength (130–1000). Levels at 1000, 2000, 3200, 4600, 6200, 8000, 10000, 12200, 14700, 17500, 20600, 24300, 28700, 34000 (level 15).
- **Camp stock size:** each type is worth 150 strength: 19 Noviates, 15 Synesis, 6 Assassins or 4 Katafractes, about 1500 gold.
- **Two players at the same camp on the same simultaneous day clash**, as with a mine. The market never clashes.
- **More movement from a talent counts from the next morning.**
- **Every match gets its own seed**, so camps and talent offers differ between matches on the same map. Guards still follow the map's seed.
- **Unit pictures are rendered from the existing models** by a small tool.

## Issues to know about

1. **Hired units don't fight yet.** Guards are still beaten automatically, so an army is only shown. The same goes for experience: it is easy until battles are connected.
2. **Only gold has a use.** Metals, materials and food can't be spent on anything until cities exist, so for now everybody will sell them for gold.
3. **Four unit types, one faction.** Camps will repeat themselves until there are more units.
4. **Manpower does nothing yet either**, because it isn't traded and camps don't ask for it.

## Resources needed from you

Nothing blocks the work; until then you see a colour and a letter.

1. **Icons**, square PNG with transparency, 128 px: `gold`, `metals`, `materials`, `food`, `manpower`, `experience`.
2. **Talent icons**, same format, one per skill: `logistics`, `commerce`, `diplomacy`, `learning` (perks may share them).
3. **Your eye, once:** I stop and show pictures of all four windows after Task 9.
4. Later, when you like: real talent names and numbers, unit prices.

---

## Design

### 1. Rules

**Market.** Base value of one unit: gold 1, metals 100, materials 100, food 25, manpower 50 (not traded). You get 50 % of the value, always in whole lots, rounded in the market's favour:

| Give → get | Lot | Give → get | Lot |
|---|---|---|---|
| gold → metals | 200 for 1 | metals → gold | 1 for 50 |
| gold → food | 50 for 1 | food → gold | 1 for 12 |
| metals → materials | 2 for 1 | metals → food | 1 for 2 |

**Army.** 7 places. Units of a type already there join that stack. A type without a place can't be hired.

**Mercenary camp.** Offer = 2 different unit types from the match's seed, the camp and the week (days 1–7, 8–14, …). What is hired out comes back only with the new week.

**Hero growth.** Every level above the first gives one talent choice. Offer: up to 2 learnable talents with a requirement plus up to 2 without, drawn by weight; if one group is short, the other fills up. It follows from the match's seed, the hero and how many talents it has.

**Placeholder talents** (16, data only):

| Skill, ranks I / II / III | Each rank | Perk (needs) | Gives |
|---|---|---|---|
| Logistics | +10 % movement | Forced March (Logistics II) | +6 movement |
| Commerce | market gives 10 points more | Caravan Master (Commerce I) | +5 points, +3 movement |
| Diplomacy | hiring −10 % | Recruiter (Diplomacy II) | −5 % price, +5 % experience |
| Learning | +10 % experience | Field Studies (Learning I) | +5 % experience, +3 movement |

### 2. Windows

```
Market                                    Mercenary camp            new offer in 4 days
 YOU GIVE            YOU GET               [pic] Assassin       6 left   260 gold each
 [Gold ][Metals]     [Gold ][Metals]             [-] ===o------ [+] [Max]   3
 [Mater][Food  ]     [Mater][Food  ]       [pic] Magi Noviate  19 left    80 gold each
 200 gold for 1 metal                            [-] o--------- [+] [Max]   0
 [-] =====o------- [+] [Max]               Army [12][ 5][  ][  ][  ][  ][  ]
 1000 gold -> 5 metals  [Trade] [Close]    780 of 2000 gold            [Hire] [Close]

Treasure chest                            Aurelia · level 3
 +-------------+  +--------------+         BUILD ON WHAT YOU KNOW   LEARN SOMETHING NEW
 | 1000 gold   |  | 500          |         [Logistics II ][Forced…] [Diplomacy I][Learning I]
 |             |  | experience   |         [   Learn    ][ Learn ] [  Learn    ][  Learn   ]
 |   [Take]    |  |   [Take]     |         Known: Logistics I
 +-------------+  +--------------+                                                [Later]
                         [Later]
```

HUD: the level is a button (*Level 2*, or *Level up!* while a choice waits) that opens the hero's talents; the seven places show the army. Everything fits 820×460 units, buttons ≥ 52.

### 3. How it fits together

```
window ── perform(order) ──> HeroController ──> AdventureEngine.submit ──> order handler
   ^                               |                                          | asks the same
   └── asks TradeRate / HireOffers │<── events ── EventPlayer (stock, map) <──┘ pure functions
       / TalentOffers              └── level gained? -> talent window
```

| Part | Job |
|---|---|
| `SiteOrder` / `SiteOrderHandler` | Base of orders given **at a place**: own hero, standing at the visit tile, thing not gone, place offers this. `TradeOrder`, `HireOrder`, `ChooseOrder` add only their own check and effect |
| `TradeEffect`, `HireEffect`, `ChoiceEffect` | What a place offers, as data (`extends OpenScreenEffect`) |
| `TradeRate`, `HireOffers`, `TalentOffers` | The pure answers (rates; units left and prices; talents on offer) |
| `HeroGrowth` | The only code that gives experience |
| `AdventureHero` | + army, experience, talents, stats (`StatBlock` on a small hero catalog) |
| `MatchWindows` | Opens every window of a match (moved out of `HeroController` and `MatchScreen`) |
| `InteractionScreen._perform` | The one way a window gives an order; blocks the window meanwhile |
| `ChoiceScreen` → `ChestScreen`, `TalentScreen` | One card window, two sources of cards |
| `ResourceChip`, `AmountPicker`, `ChoiceCard`, `UnitBadge` | Shared widgets, also used by the HUD |

**No "waiting for an answer" state in the rules:** the chest simply stays on the map, and open level-ups follow from level minus talents. So nothing can block a day, a rewind or a server deadline.

**Reused as they are:** `VisitContext`, `StatRegistry` / `StatBlock` / `StatModifierDef`, `MapGenRandom`, `ArmyStack`, `JsonReader`, `DayEndStep`, `EventPlayer`, `ModalPanel`, `TouchButton`, `ResourceText`, `RejectionText`, `UnitVisualCatalog`, `ModelFigure`.
**Extracted so nothing is written twice:** weighted drawing (from `GuardArmies`), "how many units make this strength" (from `GuardArmies`), the strict unit table (from `UnitPowerTable`), the own-hero check (from `MoveHeroHandler`), resource amounts as JSON (from `IncomePaidEvent`), the count badge (from `ActorIcon`), the resource entry (from `ResourceBar`).

## Global Constraints

- `sim/`: integers only, no Nodes, sorted iteration, expected failures as values, never `push_error`. No global randomness: only `AdventureState.random_for`.
- The client changes no state: windows give orders and read `context.state`.
- Every order and event type is registered in its codec. Data defs take `RefCounted` and cast in the leaves (leak traps in CLAUDE.md).
- New objects or changed `value`s are not allowed: the golden map hashes and `GENERATOR_VERSION` (2) must not change.
- **No test depends on shipped prices, powers or talent numbers**, except the ones that check the shipped data itself: `ArmyFixtures` (powers weak 8, fair 10, strong 26, mighty 41) and a new `TalentFixtures` make up their own.
- Touch: buttons and sliders ≥ 52 units, nothing by hover only, no keyboard focus. Windows fit 820×460.
- `--import` after new `class_name` scripts or assets.
- Branch `m20-interaction-screens` from `main`; commits `m20: <summary>`, by path. `docs/factions/*.md` have changes of yours: never commit them. No merge or push without your word.
- **Every task:** write the tests → `-gselect=<file>`, see them fail → implement → green → whole suite → commit. Suite in four parts side by side: `sim/adventure`, `sim/mapgen`, the other `sim/` folders, `client` + `tools`; two at a time with less than 2 GB of free memory. Compare the test counts and look for "leaked". Looks are checked with screenshots instead.

## Review Focus

1. **Close, Esc or a second press while an order is being shown:** exactly one order, the window stays until it is done. `test_a_busy_window_ignores_everything` (Task 6).
2. **Damaged or forged orders** (amount 0, −1, 2^62, unknown option, unknown unit): refused, state unchanged. `test_absurd_amounts_are_refused` (Tasks 2, 3), `test_unknown_option` (Task 5).
3. **Several levels at once:** one choice after the other, none lost. `test_two_levels_at_once` (Task 4), `test_choices_follow_each_other` (Task 9).
4. **A postponed choice after a rewound day or saving:** the same talents again. `test_the_offer_never_changes` (Task 4).
5. **An army with 7 other types:** the camp says "No room in the army" and *Hire* is off. `test_a_full_army` (Tasks 3, 8).

## Files

```
sim/data/adventure/        talent_def.gd, hero_growth_def.gd; effects/ trade_effect.gd, hire_effect.gd, choice_effect.gd
sim/stats/                 hero_stat_ids.gd
sim/units/                 unit_number_table.gd, unit_price_table.gd
sim/adventure/             resource_amounts.gd
sim/adventure/heroes/      hero_army.gd, hero_growth.gd, talent_offers.gd
sim/adventure/sites/       trade_rate.gd, hire_offers.gd
sim/adventure/orders/      site_order(.gd, _handler.gd); trade_, hire_, choose_, learn_talent_ (order + handler)
sim/adventure/events/      resources_paid, units_hired, experience_gained, hero_levelled, talent_learned
sim/adventure/match/       new_week_step.gd
data/                      stats/hero_stat_catalog.tres, units/unit_prices.json,
                           adventure/hero_growth.tres, adventure/talents/<id>.tres (16)
client/ui/                 amount_picker.gd, choice_card.gd, icon_badge.gd
client/adventure/          resource_chip.gd, unit_badge.gd, match/match_windows.gd, match/hud/army_row.gd,
                           heroes/talent_icons.gd + .tres,
                           screens/{market,hire,choice,chest,talent}_screen.gd, scenes for all but choice
tools/                     unit_portraits.gd -> assets/ui/portraits/<unit id>.png
tests/helpers/             talent_fixtures.gd
```

---

### Task 1: Branch and specs

**Files:** create in `docs/strategic design/`: `hero-talents.md`, `resources-and-economy.md`, `armies.md` (all Draft; what M20 doesn't build stays Planned inside them). Modify `heroes.md` (levels, stats), `items-and-map-sites.md` (§1 growth dwellings, §2 visit limits, §4 table, §6), `map-turns-and-orders.md` (§1 new week, §4.4 chest, §5 randomness), `strategic-overview.md` and `README.md` (status), `docs/ui/match-screen.md` (§3, §4), `docs/README.md` if a folder's line changes.

- [ ] Create the branch, copy this plan, write Design §1 and §2 into the docs. The growth-dwelling rule (nearest own city, tie by id) goes to `items-and-map-sites.md` as **Planned**; "7-day weeks" becomes settled.
- [ ] `map-turns-and-orders.md` §5: camps and talents don't use the per-day generator; their result is worked out from the match's seed, so a rewound day shows the same offers.
- [ ] Commit.

### Task 2: Orders at a place, and the market

**Files:** create `site_order*.gd`, `trade_order.gd`, `trade_handler.gd`, `trade_effect.gd`, `trade_rate.gd`, `resource_amounts.gd`, `resources_paid_event.gd`; modify `game_resource_def.gd` + 5 resources, `market.tres`, `adventure_player.gd`, `visit_context.gd`, `map_object_def.gd`, `adventure_order_handler.gd`, `move_hero_handler.gd`, `income_paid_event.gd`, `order_result.gd`, `rejection_text.gd`, both codecs, `adventure_services.gd`, `tests/helpers/codec_checks.gd`. Tests: `tests/sim/adventure/sites/test_trade.gd`, `orders/test_site_orders.gd`, `test_adventure_codecs.gd`, `test_adventure_content.gd`.

**Produces:**
- `GameResourceDef.value: int`, `tradable: bool`. `AdventurePlayer.can_pay(costs: Dictionary[StringName, int]) -> bool`, `pay(costs)`. `VisitContext.pay(costs)` (emits `ResourcesPaidEvent(player, amounts)`), `use_up()` (takes the object and emits `ObjectTakenEvent`; `VisitService` uses it too). `ResourceAmounts.encode(amounts) -> Dictionary`, `decode(d) -> Dictionary[StringName, int]`.
- `MapObjectDef.offer(type: Script) -> VisitEffect`: the first visit effect of that class, or null. Windows and handlers both use it.
- `SiteOrder extends AdventureOrder`: `hero_id`, `object_id`. `SiteOrderHandler`: `validate` / `apply` are final; subclasses override `_offer_type() -> Script`, `_check(visit: VisitContext, offer: VisitEffect, order: SiteOrder) -> AdventureOrderResult`, `_carry_out(visit, offer, order) -> void`. `AdventureOrderHandler.check_hero(state, player, hero_id) -> AdventureOrderResult` (static).
- Codes: `NOT_THERE = 31` ("The hero isn't there"), `NOT_ON_OFFER = 32` ("Not on offer"), `ARMY_FULL = 33` ("No room in the army"); too little gold is the existing `NOT_ENOUGH_RESOURCE`.
- `TradeRate.of(give: GameResourceDef, get: GameResourceDef, percent: int) -> TradeRate` (`give_lot`, `get_lot`; null if either isn't tradable or both are the same). `TradeEffect.return_pct := 50`. `TradeOrder.new(player, hero_id, object_id, give, get, lots)`, `lots` 1 to `MAX_LOTS := 1_000_000`.

Rate: with `need = value(get) × 100` and `worth = percent × value(give)`: if `need >= worth`, `ceil(need / worth)` for 1, else 1 for `floor(worth / need)`.

- [ ] `test_trade.gd`: `test_rates` (the six lots of Design §1, food → metals 8 for 1); `test_never_a_profit` (all pairs, percent 1 to 100: value got × 100 ≤ value given × percent); `test_manpower_is_not_traded`; `test_trade` (hero 1 at (3, 8), 2000 gold, 5 lots → 1000 gold and 15 metals; events `resources_paid`, `resource_gained`); `test_too_poor` (11 lots → `NOT_ENOUGH_RESOURCE`, `to_dict()` unchanged); `test_absurd_amounts_are_refused` (0, −1, 2^62 → `NOT_ON_OFFER`).
- [ ] `test_site_orders.gd`, with trades: unknown hero, another player's hero, a tile beside the market, a place without a market (`NOT_THERE` for both), a taken object, no movement left (allowed).
- [ ] `CodecChecks.missing`: look at all descendants and skip classes that are themselves a base, so that `SiteOrder` needs no `TYPE` and its children are found.
- [ ] Implement, commit.

### Task 3: Unit prices, armies and the mercenary camp

**Files:** create `unit_number_table.gd`, `unit_price_table.gd`, `unit_prices.json`, `hero_army.gd`, `hire_effect.gd`, `hire_offers.gd`, `hire_order.gd`, `hire_handler.gd`, `units_hired_event.gd`, `new_week_step.gd`; modify `unit_power_table.gd`, `tools/unit_power.gd`, `tools/balance/unit_power_formula.gd`, `map_gen_random.gd`, `guard_armies.gd`, `adventure_content.gd`, `adventure_rules.gd`, `adventure_state.gd`, `adventure_hero.gd`, `adventure_match_factory.gd`, `mercenary_camp.tres`, `army_fixtures.gd`. Tests: `sites/test_hire.gd`, `heroes/test_hero_army.gd`, `test_adventure_state.gd`, `match/test_day_end.gd`, `units/test_unit_price_table.gd`, `tools/test_unit_power_formula.gd`; `test_guard_armies.gd` and `test_unit_power_table.gd` stay unchanged and green.

**Produces:**
- `UnitNumberTable` (strict "unit id → whole number" JSON; the present code of `UnitPowerTable`), with `UnitPowerTable` and `UnitPriceTable` (key `gold`, file `data/units/unit_prices.json`) naming only path, key and label. `AdventureRules.unit_price(id) -> int`, `units_for(id, strength) -> int` (rounded, at least 1; used by `GuardArmies`).
- `tools/unit_power.gd` fills both files (price = power × 10), keeping hand-made values; `--table=power|prices` limits it.
- `MapGenRandom.pick(weights: PackedInt32Array) -> int` (one roll, the index; `GuardArmies` uses it with the same rolls as today).
- `AdventureState`: `seed: int`, `VERSION := 2`, `week() -> int` (from 0), `days_to_new_week() -> int`, `random_for(salt: int, id: int, nth: int) -> MapGenRandom`, `hired(object_id, unit_id) -> int`, `note_hired(object_id, unit_id, count)`, `clear_hired()`. `AdventureMatchFactory.new_state(map, rules, match_seed := 0)`.
- `HeroArmy`: `stacks: Array[ArmyStack]`, `has_room(unit_id, count) -> bool`, `add(unit_id, count)`; `AdventureHero.army`.
- `HireEffect`: `types := 2`, `worth := 150`. `HireOffers.of(state, object_id) -> Array[ArmyStack]` (what is left; count 0 = hired out), `HireOffers.price(rules, hero, unit_id) -> int` (rounded up, at least 1; Task 4 adds the discount). `HireOrder.new(player, hero_id, object_id, unit_id, count)`; `UnitsHiredEvent.used_id()` is the camp.

- [ ] `test_hire.gd` (own units): `test_counts_are_worth_150` (weak 19, fair 15, strong 6, mighty 4); `test_same_week_same_offer` (days 1 and 7, after JSON); `test_offers_vary` (over 60 camp-weeks every unit appears, always 2 different ones); `test_the_seed_matters`; `test_hiring` (2 strong at 260: 2000 → 1480 gold, stack "strong" 2, offer 4 left); `test_joins_the_stack`; `test_more_than_there_are` and `test_absurd_amounts_are_refused` (`NOT_ON_OFFER`); `test_too_poor`; `test_a_full_army` (7 other types → `ARMY_FULL`, a type it has is still fine).
- [ ] `test_day_end.gd`: hired units are back on day 8, not on day 7. `test_adventure_state.gd`: seed, army and hired units survive copy and JSON; an unknown unit in an army is reported; `test_copy_is_independent` covers the new fields.
- [ ] `test_clash_finder.gd`: two heroes in one territory hire at the same camp → a `USED` clash that names it.
- [ ] Implement, run the tool once to write the prices, commit.

### Task 4: Experience, levels and talents

**Files:** create `hero_stat_ids.gd`, `hero_stat_catalog.tres`, `hero_growth_def.gd` + `.tres`, `talent_def.gd` + 16 talents, `hero_growth.gd`, `talent_offers.gd`, `learn_talent_order.gd`, `learn_talent_handler.gd`, three events, `tests/helpers/talent_fixtures.gd`; modify `adventure_hero.gd`, `adventure_content.gd`, `adventure_rules.gd`, `guard_contact.gd`, `grant_experience_effect.gd`, `visit_effect.gd`, `visit_service.gd`, `visit_context.gd`, `training_ground.tres`, `passive_abilities.gd`, `trade_handler.gd`, `hire_offers.gd`. Tests: `heroes/test_hero_growth.gd`, `heroes/test_talents.gd`, `visits/test_visits.gd`, `orders/test_move_hero.gd`, `test_adventure_content.gd`.

**Produces:**
- `HeroStatIds`: `MOVEMENT`, `EXPERIENCE_PCT`, `TRADE_PCT` (0–50), `HIRE_DISCOUNT_PCT` (0–90). `AdventureRules.hero_stats: StatRegistry`, `hero_growth: HeroGrowthDef`, `talent(id)`, `talent_ids()`.
- `HeroGrowthDef`: `thresholds: PackedInt32Array`, `guard_experience_pct := 100`, `offers_deeper := 2`, `offers_new := 2`, `level_at(experience) -> int`. `TalentDef`: `id`, `display_name`, `description`, `requires: Array[StringName]`, `weight := 10`, `modifiers: Array[StatModifierDef]`.
- `AdventureHero`: `experience`, `talents: Array[StringName]` (in the order learned), `level()`, `open_choices()`, `stat(id) -> int`, `learn(talent_id)` (rebuilds its stats; source `talent:<id>`), `has_visited(object_id)`, `note_visit(object_id)`; `max_moves()` is `stat(MOVEMENT)`.
- `HeroGrowth.gain(hero, amount) -> Array[AdventureEvent]`: `ExperienceGainedEvent(player, hero_id, amount)` and, if the level changed, one `HeroLevelledEvent(player, hero_id, level)`. `VisitContext.gain_experience(amount)` uses it.
- `TalentOffers.of(state, hero) -> Array[TalentDef]`: empty without an open choice; deeper ones first. `LearnTalentOrder.new(player, hero_id, talent_id)`, `TalentLearnedEvent(player, hero_id, talent_id)`.
- `TradeEffect.percent_for(hero) -> int`; `HireOffers.price` counts the discount.

`GrantExperienceEffect` now only grants; the training ground opens its window with an `OpenScreenEffect` of its own, as the chest did. `ONCE_PER_HERO`: later visits only run effects that have a window.

- [ ] `test_hero_growth.gd` (own thresholds 1000, 2000, 3200): `test_levels` (999 → 1, 1000 → 2, 3200 → 4, a million → 4); `test_two_levels_at_once` (900 + 1100 → level 3, one event, 2 open choices); `test_experience_bonus` (500 with +10 % → 550); `test_a_beaten_guard_gives_its_strength` (300).
- [ ] `test_talents.gd` (own talents): `test_no_offer_without_a_choice`; `test_two_deeper_and_two_new`; `test_a_short_group_is_filled_up`; `test_requirements`; `test_the_offer_never_changes` (JSON, other players' turns, next day, rewound day); `test_nothing_left_to_learn` (open choice, empty offer); `test_learning` (stats change, `moves` don't, the next morning has the new maximum); `test_only_what_is_offered` (`NOT_ON_OFFER`); `test_better_rates_and_prices` (60 %: 167 gold for 1 metal; 10 % off 81 gold → 73).
- [ ] `test_visits.gd`: the training ground gives 500 once per hero, in passing too; the second visit only opens the window; another hero still learns there.
- [ ] Content checks: unknown requirement, a talent nobody can ever learn (circle), a modifier on an unknown stat or with a condition, thresholds that don't rise. The shipped 16 talents and a hero that learned all: percent stays ≤ 100, prices ≥ 1.
- [ ] Implement, commit.

### Task 5: The chest, and all orders together

**Files:** create `choice_effect.gd`, `choose_order.gd`, `choose_handler.gd`; modify `treasure_chest.tres`, `grant_resource_effect.gd`, `grant_experience_effect.gd`, `visit_service.gd`. Tests: `sites/test_choice.gd`, `test_visits.gd`, `match/test_adventure_engine.gd`, `match/test_match_replay.gd`.

**Produces:** `ChoiceEffect.options: Array[VisitEffect]` (at least 2, none with a window); `VisitEffect.what() -> String` ("1000 gold", `describe()` puts "Visit: " in front), `gives() -> StringName` (resource id or `&"experience"`, for the picture), `uses_up() -> bool` (false for a choice: `VisitService` leaves the object). `ChooseOrder.new(player, hero_id, object_id, option)`.

- [ ] `test_choice.gd`: `test_the_chest_stays_until_the_choice`; `test_taking_gold` (+1000, gone, events `resource_gained`, `object_taken`); `test_taking_experience`; `test_unknown_option` (−1, 2); `test_only_once`; passing over it changes nothing.
- [ ] Extend `test_a_day_that_counts_is_the_day_the_player_saw`: a camp and a market in territory B; after each walk a random order that fits the place; compare the whole hero, stock and camp. `_played()` in the replay test gets one of each new order, so replay and JSON in the middle of a turn cover them.
- [ ] Implement, commit.

### Task 6: Windows that act

**Files:** create `match_windows.gd`; modify `hero_controller.gd`, `match_screen.gd`, `map_preview.gd` (gives each match a random seed), `interaction_context.gd`, `interaction_screen.gd`, `interaction_screen_def.gd`, `match_hud.gd`, `match_screen_driver.gd` (`window()` = the topmost visible one). Tests: `screens/test_interaction_screens.gd`, `match/test_match_screen.gd`, `match/test_match_hud.gd`.

**Produces:**
- `HeroController.perform(order) -> AdventureOrderResult` (coroutine): submit, play the events, refresh the HUD and what can be tapped, then open the talent window for a hero that went up a level. `move()` uses it.
- `MatchWindows`: `open_place(hero_id, object_id, screen, gained := {})`, `open_talents(hero_id)`, `open_kingdom()`, `register(events: EventPlayer)`.
- `InteractionContext.perform: Callable`, `offer(type: Script) -> VisitEffect`. `InteractionScreenDef.close_text := "Close"`.
- `InteractionScreen._perform(order) -> AdventureOrderResult` (coroutine): until it returns, Esc, Close and all buttons of the window are off. `_refresh()` is called afterwards; a refused order shows its `RejectionText` in the window.
- The HUD takes `ResourcesPaidEvent` off the stock.

- [ ] Tests with a small test window that trades: `test_a_window_gives_an_order` (stock in the HUD and the state change while it is open); `test_a_busy_window_ignores_everything` (Esc, Close, second press: one order in the log, the window still there); `test_a_refused_order_says_why`; `test_training_tells_what_was_gained` ("500 experience", second visit "nothing"); `test_leaving_with_an_open_window_is_safe`.
- [ ] Implement: the window code leaves `HeroController`, which keeps taps, routes and `perform`. Commit.

### Task 7: Shared widgets, unit pictures and the HUD

**Files:** create `amount_picker.gd`, `choice_card.gd`, `icon_badge.gd`, `resource_chip.gd`, `unit_badge.gd`, `army_row.gd`, `talent_icons.*`, `tools/unit_portraits.gd`, 4 portraits; modify `resource_bar.gd`, `hero_panel.gd`, `match_hud.gd`, `actor_icon.gd`, `unit_visual_def.gd` (`portrait: Texture2D`) + 4 visuals. Tests: `tests/client/ui/test_amount_picker.gd`, `test_match_hud.gd`, `tests/client/adventure/test_unit_badge.gd`.

**Produces:**
- `AmountPicker`: `setup(maximum)`, `value`, signal `changed(value)`; −, slider, +, *Max*; never outside 0..maximum.
- `ResourceChip.create(def, rules_text := true)` with `set_amount(amount, affordable := true)`; `UnitBadge.create(type: UnitType, visuals, count)` (picture or initials, count badge); `ArmyRow.show_army(army, visuals)`.
- `ChoiceCard.create(title, text, icon, color, button_text, pressed)`; without an icon a tile in `color` with the first letter. `TalentIcons.icon_for(talent, rules)`: its own, else that of the skill it needs.
- `MatchHud` signal `level_pressed`; `HeroPanel` shows army and level button.
- `godot --path godot_files -s res://tools/unit_portraits.gd -- [--unit=<id>]` renders `assets/ui/portraits/<id>.png` (128 px, transparent) from the unit's visual.

- [ ] Tests: `test_picker_stays_in_range` (a smaller maximum pulls the value down; 0 disables it); `test_badge_falls_back_to_initials`; `test_army_in_the_hud`; `test_level_button` ("Level 1"; "Level up!" with an offer; "Level 4" when nothing is left to learn); `test_nothing_overlaps` with 7 stacks of 99999 and *Level up!*.
- [ ] Implement, run the tool, look at the four pictures and the HUD at 820×460. Commit.

### Task 8: Market and hiring window

**Files:** create `market_screen.gd` + `.tscn`, `hire_screen.gd` + `.tscn`; modify `defs/market.tres`, `defs/mercenary_camp.tres`. Tests: `screens/test_market_screen.gd`, `screens/test_hire_screen.gd`.

Resources lie 2×2 per side, so that the market fits the height of 460. *Hire* gives one order per chosen row; each row's maximum counts what the other row would cost.

- [ ] Market: `test_rate_and_result` ("200 gold for 1 metals" worded by `ResourceText`, 5 lots → "1000 gold → 5 metals"); `test_the_same_resource_on_both_sides_is_impossible` (choosing it swaps the sides); `test_max` (10 lots with 2000 gold); `test_trading_updates_everything` (window, HUD, the maximum); `test_nothing_to_give` (*Trade* off).
- [ ] Hiring: `test_shows_what_is_left_and_the_days`; `test_two_rows_share_the_purse`; `test_hiring_both` (two orders, army row and HUD follow); `test_hired_out`; `test_a_full_army` (text and disabled row); `test_discount_is_shown`.
- [ ] `test_fits_the_smallest_canvas` runs over all windows with real contexts. Implement, commit.

### Task 9: Chest and talent window

**Files:** create `choice_screen.gd`, `chest_screen.gd` + `.tscn`, `talent_screen.gd` + `.tscn`, `defs/talents.tres`; modify `defs/chest.tres`, `tools/match_capture.gd` (states `market`, `hire`, `chest`, `talents`; `window` goes). Tests: `screens/test_choice_screens.gd`, `match/test_match_screen.gd`.

**Produces:** `ChoiceScreen` with `_choices() -> Array` of `{group, title, text, icon, color, order}` objects (class `Choice` inside it) and `_button_text()`; the subclasses give nothing else but these and the "Known: …" line. While a choice is carried out the window is hidden; afterwards it shows the next choices, or closes if there are none.

- [ ] Tests, by tapping on the match screen: `test_gold_from_a_chest` (HUD +1000, chest gone, window closed); `test_later_leaves_the_chest` (still there, tapping the hero opens it again); `test_experience_from_a_chest_can_level_up` (a hero one point short of level 2: the talent window follows, never two windows visible); `test_choices_follow_each_other` (2 open choices: two rounds, then closed); `test_later_keeps_the_level_up` (button in the HUD, same four talents); `test_talents_can_be_looked_at_any_time`; `test_level_up_after_a_guard` (after the walk is over).
- [ ] Implement. **Stop: show pictures** of all four windows and the HUD at 1280×720, 1560×720 and UI 150 %. Commit.

### Task 10: Measure, document, review

(State on 2026-12-29: Tasks 1 to 9 are done, of this one only the docs. The comparison of the 3D look with `main` and the independent
review of the branch have not been done.)

- [ ] `match_capture.gd` on `four_corners`: the numbers of the 3D look are the same as on `main` (nothing new is drawn on the map).
- [ ] Docs of Task 1: status. `docs/art/`: how to make unit pictures and where icons go. CLAUDE.md: status; orders at a place, `offer`, `random_for`, hero stats and talents, `HeroGrowth`, unit prices (**a new unit also needs a price**, the same tool), `perform` / `MatchWindows` / `ChoiceScreen`, the new widgets and commands.
- [ ] New test files alone (leaks), `--headless --verbose --quit-after 120`, one fresh independent review of the whole branch (superpowers:requesting-code-review), fixes, whole suite. Commit.
- [ ] Final message: pictures, the review's findings, my rulings, how to merge.

## Verification by hand

`godot --path godot_files` → *World map* → Border Duel, seed 1 → *Play*.
1. **Market:** sell metals for gold. The stock in the HUD changes while the window is open.
2. **Mercenary camp:** hire two types. The army appears in the seven places; come back the same week (less left) and on day 8 (new offer).
3. **Chest:** walk over it (nothing), stop on it, press *Later*, open it again, take the experience.
4. **Level up:** beat guards up to 1000 experience, press *Later*, end the day, press *Level up!*: the same four talents. Learn Logistics; the next morning has 66 movement.
5. **Two players:** both end their turns; the taken chest is gone for the other player too.
6. The same with UI 150 % in a 1560×720 window.

## How I would build it

In this session, task by task, with one fresh reviewer over the whole branch at the end, as in M19: Tasks 3 to 9 build on each other's interfaces, so a new agent per task would mostly re-read the same code. If you prefer an independent review after every task (subagent-driven: more thorough, clearly more expensive), say so.
