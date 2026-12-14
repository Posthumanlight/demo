extends GutTest
## Using active abilities through the engine (docs/design/abilities.md §3.1): validate → pay → resolve, the
## deal_damage operation, previews, and the atomicity of a rejected ability.

const Code = OrderResult.Code
const TP := CommanderStatIds.TACTICS_POINTS
const ENERGY := &"energy"

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


## Commander (magic 3, TP 10) on side 1 acts first (all speeds 0, side 1 first, commander first).
## Unit 1: friendly at (5,0); unit 2: hostile at (2,0), 4 × 50 HP; unit 3: hostile at (2,1), 4 × 50 HP;
## unit 4: hostile at (6,1), outside a Bombard at (2,0).
func _commander_battle(max_tp: int = 10, hostile_count: int = 4) -> BattleState:
	var abilities: Array[AbilityDef] = [AbilityFixtures.strike(), AbilityFixtures.bombard()]
	var state := BattleBuilder.new().map(["........", "........"]) \
		.unit(1, Vector2i(5, 0)) \
		.unit(2, Vector2i(2, 0)).with_stats({StatIds.HP: 50}).count(hostile_count) \
		.unit(2, Vector2i(2, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.HP: 50}).count(4) \
		.commander(1, {CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: max_tp}, abilities) \
		.build()
	services.engine.start_battle(state)
	return state


static func _line_shot() -> AbilityDef:
	var targeting := AbilityFixtures.cell_targeting(AbilityFixtures.line(6), TargetFilter.Relation.HOSTILE)
	var ops: Array[AbilityOperation] = [AbilityFixtures.attack_damage(75)]
	var costs: Array[AbilityCost] = [AbilityFixtures.pool_cost(ENERGY, 15), AbilityFixtures.cooldown(2)]
	return AbilityFixtures.active(&"line_shot", targeting, ops, costs, true, true)


## Gunship (unit 1, attack 10 × 2, energy 20, speed 5: acts first) at (0,0); hostiles (units 2, 4) at
## (2,0) and (4,0), friendly (unit 3) at (3,0) between them, all 1 × 100 HP.
func _gunship_battle(max_energy: int = 20) -> BattleState:
	var state := BattleBuilder.new().map(["........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 10, StatIds.MAX_ENERGY: max_energy, StatIds.SPEED: 5}) \
			.count(2).with_ability(_line_shot()) \
		.unit(2, Vector2i(2, 0)).with_stats({StatIds.HP: 100}) \
		.unit(1, Vector2i(3, 0)).with_stats({StatIds.HP: 100}) \
		.unit(2, Vector2i(4, 0)).with_stats({StatIds.HP: 100}) \
		.build()
	services.engine.start_battle(state)
	return state


static func _of_type(events: Array[BattleEvent], type: GDScript) -> Array:
	return events.filter(func(e: BattleEvent) -> bool: return is_instance_of(e, type))


static func _strike(state: BattleState, target_id: int) -> UseAbilityOrder:
	return UseAbilityOrder.new(state.commander_of(1).id, &"strike", AbilityTarget.unit(target_id))


## Everything a rejected ability must leave untouched.
static func _snapshot(state: BattleState) -> Dictionary:
	var cooldowns := {}
	var energy := {}
	for actor in state.sorted_actors():
		var cd := {}
		for id in actor.abilities_state.cooling_ids():
			cd[id] = actor.abilities_state.cooldown(id)
		cooldowns[actor.id] = cd
		var pool := actor.pools.pool(ENERGY)
		if pool != null:
			energy[actor.id] = pool.current
	var tp := state.side_pool(1, TP)
	var t := state.turns
	var hp := {}
	for unit in state.sorted_units():
		hp[unit.id] = [unit.health.count, unit.health.top_hp]
	return {
		"tp": tp.current if tp else -1,
		"energy": energy,
		"cooldowns": cooldowns,
		"draws": state.random.draws,
		"turns": [t.round_number, t.order.duplicate(), t.index, t.moved, t.actions_used, t.actions_allowed, t.ended],
		"hp": hp,
	}


# --- Strike -------------------------------------------------------------------------------------------

func test_strike_hits_for_formula_damage_pays_tp_and_keeps_the_turn() -> void:
	var state := _commander_battle()
	var commander := state.commander_of(1)
	assert_eq(state.turns.active_id(), commander.id, "the commander acts first")
	var result := services.engine.submit(state, _strike(state, 2))
	assert_true(result.is_ok(), result.message)
	var dealt := _of_type(result.events, DamageDealtEvent)
	assert_eq(dealt.size(), 1)
	var d := dealt[0] as DamageDealtEvent
	assert_eq([d.source_id, d.target_id, d.amount], [commander.id, 2, 24], "15 + 3 × 300 % = 24, defence 0")
	assert_false(d.critical)
	assert_eq(d.trace.from_source(&"ability:strike").size(), 1, "the base amount names the ability")
	assert_eq(state.side_pool(1, TP).current, 5)
	assert_eq(state.turns.active_id(), commander.id, "Strike is free: the turn continues")
	assert_eq(state.turns.actions_used, 0)


func test_strike_events_announce_the_ability_after_paying() -> void:
	var state := _commander_battle()
	var commander := state.commander_of(1)
	var result := services.engine.submit(state, _strike(state, 2))
	var types: Array[StringName] = []
	for e in result.events:
		types.append(e.event_type())
	assert_eq(types.slice(0, 3), [UnitPoolChangedEvent.TYPE, AbilityUsedEvent.TYPE, DamageDealtEvent.TYPE] as Array[StringName])
	var used := result.events[1] as AbilityUsedEvent
	assert_eq([used.actor_id, used.ability_id, used.target.unit_id, used.affected_ids], [commander.id, &"strike", 2, [2]])
	assert_eq(used.area_cells, [Vector2i(2, 0)] as Array[Vector2i])


func test_strike_twice_then_not_enough_tactics_points() -> void:
	var state := _commander_battle()
	assert_true(services.engine.submit(state, _strike(state, 2)).is_ok())
	assert_true(services.engine.submit(state, _strike(state, 2)).is_ok(), "TP 5 pays a second Strike")
	assert_eq(state.side_pool(1, TP).current, 0)
	var third := services.engine.submit(state, _strike(state, 2))
	assert_eq(third.code, Code.NOT_ENOUGH_RESOURCE)


# --- Bombard ------------------------------------------------------------------------------------------

func test_bombard_hits_hostiles_in_the_square_only() -> void:
	var state := _commander_battle()
	var friendly_before := [state.unit(1).health.count, state.unit(1).health.top_hp]
	var order := UseAbilityOrder.new(state.commander_of(1).id, &"bombard", AbilityTarget.at_cell(Vector2i(2, 0)))
	var result := services.engine.submit(state, order)
	assert_true(result.is_ok(), result.message)
	var targets := []
	for d: DamageDealtEvent in _of_type(result.events, DamageDealtEvent):
		targets.append([d.target_id, d.amount])
	assert_eq(targets, [[2, 16], [3, 16]], "10 + 3 × 200 % = 16 each, by distance from (2,0)")
	assert_eq([state.unit(1).health.count, state.unit(1).health.top_hp], friendly_before)
	assert_eq(state.unit(4).health.count * 50, 200, "the hostile outside the square is untouched")
	assert_eq(state.side_pool(1, TP).current, 2)
	assert_eq(state.turns.actions_used, 1, "Bombard uses the action")
	assert_eq(state.turns.active_id(), state.commander_of(1).id, "but doesn't end the turn")


func test_a_free_ability_works_after_the_action_is_used() -> void:
	var state := _commander_battle(20)
	var commander_id := state.commander_of(1).id
	var bombard := UseAbilityOrder.new(commander_id, &"bombard", AbilityTarget.at_cell(Vector2i(2, 0)))
	assert_true(services.engine.submit(state, bombard).is_ok())
	assert_eq(services.engine.submit(state, bombard).code, Code.ACTION_USED)
	assert_true(services.engine.submit(state, _strike(state, 2)).is_ok())


# --- Line Shot ----------------------------------------------------------------------------------------

func test_line_shot_pierces_hostiles_pays_energy_cooldown_and_ends_the_turn() -> void:
	var state := _gunship_battle()
	var gunship := state.unit(1)
	assert_eq(state.turns.active_id(), gunship.id)
	var order := UseAbilityOrder.new(gunship.id, &"line_shot", AbilityTarget.at_cell(Vector2i(1, 0)))
	var result := services.engine.submit(state, order)
	assert_true(result.is_ok(), result.message)
	var targets := []
	for d: DamageDealtEvent in _of_type(result.events, DamageDealtEvent):
		targets.append([d.target_id, d.amount])
	assert_eq(targets, [[2, 15], [4, 15]], "75 % of 10 × 2, hostiles only, nearest first")
	assert_eq(state.unit(3).health.top_hp, 100, "the friendly on the line is untouched")
	assert_eq(gunship.pools.pool(ENERGY).current, 5)
	assert_eq(gunship.abilities_state.cooldown(&"line_shot"), 3, "blocks the owner's next 2 turns")
	assert_ne(state.turns.active_id(), gunship.id, "Line Shot ends the turn")
	var ended := _of_type(result.events, TurnEndedEvent)
	assert_eq(ended.size(), 1)
	assert_eq((ended[0] as TurnEndedEvent).actor_id, gunship.id)


# --- Review Focus 1: a rejected ability changes nothing ------------------------------------------------

func _assert_rejected(state: BattleState, order: UseAbilityOrder, code: Code) -> void:
	var before := _snapshot(state)
	var result := services.engine.submit(state, order)
	assert_eq(result.code, code, result.message)
	assert_eq(result.events.size(), 0)
	assert_eq(_snapshot(state), before, "a rejected ability changes nothing")


func test_rejected_for_tactics_points_changes_nothing() -> void:
	var state := _commander_battle(3)
	_assert_rejected(state, _strike(state, 2), Code.NOT_ENOUGH_RESOURCE)


func test_rejected_for_energy_changes_nothing() -> void:
	var state := _gunship_battle(10)
	_assert_rejected(state, UseAbilityOrder.new(1, &"line_shot", AbilityTarget.at_cell(Vector2i(1, 0))),
		Code.NOT_ENOUGH_RESOURCE)


func test_rejected_on_cooldown_changes_nothing() -> void:
	var state := _gunship_battle()
	state.unit(1).abilities_state.start_cooldown(&"line_shot", 2)
	_assert_rejected(state, UseAbilityOrder.new(1, &"line_shot", AbilityTarget.at_cell(Vector2i(1, 0))),
		Code.ON_COOLDOWN)


func test_rejected_with_no_action_left_changes_nothing() -> void:
	var state := _commander_battle(20)
	var bombard := UseAbilityOrder.new(state.commander_of(1).id, &"bombard", AbilityTarget.at_cell(Vector2i(2, 0)))
	assert_true(services.engine.submit(state, bombard).is_ok())
	_assert_rejected(state, bombard, Code.ACTION_USED)


func test_rejected_for_an_invalid_target_changes_nothing() -> void:
	var state := _commander_battle()
	_assert_rejected(state, _strike(state, 1), Code.INVALID_TARGET)
	var gunship_state := _gunship_battle()
	_assert_rejected(gunship_state, UseAbilityOrder.new(1, &"line_shot", AbilityTarget.at_cell(Vector2i(0, 0))),
		Code.INVALID_TARGET)


func test_rejected_for_an_unknown_ability_changes_nothing() -> void:
	var state := _commander_battle()
	var order := UseAbilityOrder.new(state.commander_of(1).id, &"fireball", AbilityTarget.unit(2))
	_assert_rejected(state, order, Code.UNKNOWN_ABILITY)


func test_rejected_for_a_missing_target_changes_nothing() -> void:
	var state := _commander_battle()
	_assert_rejected(state, UseAbilityOrder.new(state.commander_of(1).id, &"strike", null), Code.INVALID_TARGET)


# --- check_usable: the target-independent part of validate (the HUD's buttons use it) ------------------

func test_check_usable_reports_costs_and_unknown_abilities() -> void:
	var state := _commander_battle(6)
	var commander := state.commander_of(1)
	var strike := services.abilities.find(commander, &"strike")
	var bombard := services.abilities.find(commander, &"bombard")
	assert_true(services.abilities.check_usable(state, commander, strike).is_ok(), "TP 6 >= 5")
	assert_eq(services.abilities.check_usable(state, commander, bombard).code, Code.NOT_ENOUGH_RESOURCE, "TP 6 < 8")
	assert_eq(services.abilities.check_usable(state, state.unit(1), strike).code, Code.UNKNOWN_ABILITY,
		"not the unit's ability")
	assert_eq(services.abilities.check_usable(state, commander, null).code, Code.UNKNOWN_ABILITY)
	var gunship := _gunship_battle()
	gunship.unit(1).abilities_state.start_cooldown(&"line_shot", 2)
	var shot := services.abilities.find(gunship.unit(1), &"line_shot")
	assert_eq(services.abilities.check_usable(gunship, gunship.unit(1), shot).code, Code.ON_COOLDOWN)


# --- Review Focus 2: the battle can end on a free ability ----------------------------------------------

func test_a_strike_kill_ends_the_battle_in_the_same_submit() -> void:
	var state := BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.HP: 10}) \
		.commander(1, {CommanderStatIds.MAGIC: 3, CommanderStatIds.MAX_TACTICS_POINTS: 10},
			[AbilityFixtures.strike()] as Array[AbilityDef]) \
		.build()
	services.engine.start_battle(state)
	var result := services.engine.submit(state, _strike(state, 2))
	assert_true(result.is_ok(), result.message)
	assert_true(state.is_over())
	assert_eq(_of_type(result.events, UnitDiedEvent).size(), 1)
	assert_true(result.events.back() is BattleEndedEvent, "nothing runs after battle_ended")
	assert_eq((result.events.back() as BattleEndedEvent).winner_sides, PackedInt32Array([1]))
	assert_eq(services.engine.submit(state, _strike(state, 1)).code, Code.BATTLE_OVER)


# --- Preview ------------------------------------------------------------------------------------------

func test_bombard_preview_equals_resolution() -> void:
	var state := _commander_battle()
	var order := UseAbilityOrder.new(state.commander_of(1).id, &"bombard", AbilityTarget.at_cell(Vector2i(2, 0)))
	var before := _snapshot(state)
	var preview := services.abilities.preview(state, order)
	assert_eq(_snapshot(state), before, "previewing changes nothing")
	assert_true(preview.result.is_ok())
	assert_eq(preview.affected_ids, [2, 3] as Array[int])
	assert_eq(preview.area_cells, [Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i])
	var result := services.engine.submit(state, order)
	for d: DamageDealtEvent in _of_type(result.events, DamageDealtEvent):
		var p: DamagePreview = preview.damage[d.target_id]
		assert_eq(p.normal.amount, d.amount)
		assert_eq(p.kills_normal, d.killed)
		assert_eq(p.crit_chance, 0)


func test_line_shot_preview_equals_resolution() -> void:
	var state := _gunship_battle()
	var order := UseAbilityOrder.new(1, &"line_shot", AbilityTarget.at_cell(Vector2i(1, 0)))
	var preview := services.abilities.preview(state, order)
	assert_eq(preview.affected_ids, [2, 4] as Array[int])
	var result := services.engine.submit(state, order)
	for d: DamageDealtEvent in _of_type(result.events, DamageDealtEvent):
		assert_eq((preview.damage[d.target_id] as DamagePreview).normal.amount, d.amount)


func test_commander_preview_shows_no_crit_branch() -> void:
	var state := _commander_battle()
	var preview := services.abilities.preview(state, _strike(state, 2))
	var p: DamagePreview = preview.damage[2]
	assert_eq(p.crit_chance, 0, "a commander has no crit, so the client shows no crit branch")
	assert_eq(p.normal.amount, 24)
	assert_eq(p.critical.amount, p.normal.amount, "no crit multiplier either")
	assert_eq(p.kills_normal, 0)


func test_preview_of_an_invalid_order_reports_why() -> void:
	var state := _commander_battle(3)
	var preview := services.abilities.preview(state, _strike(state, 2))
	assert_eq(preview.result.code, Code.NOT_ENOUGH_RESOURCE)
	assert_true(preview.affected_ids.is_empty())
