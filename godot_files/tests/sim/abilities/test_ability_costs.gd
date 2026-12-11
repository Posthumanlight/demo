extends GutTest
## Ability costs (docs/design/abilities.md §4): pool costs (own / side), cooldowns and the cooldown tick.

const Code = OrderResult.Code
const TP := CommanderStatIds.TACTICS_POINTS


func _state() -> BattleState:
	return BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.MAX_ENERGY: 20}) \
		.unit(2, Vector2i(3, 0)) \
		.commander(1, {CommanderStatIds.MAX_TACTICS_POINTS: 10}).build()


func test_side_cost_spends_tactics_points_from_the_commander() -> void:
	var state := _state()
	var cost := AbilityFixtures.pool_cost(TP, 4, PoolCost.Scope.SIDE)
	var user := state.unit(1)
	assert_true(cost.check(state, user, &"x").is_ok())
	var events := cost.pay(state, user, &"x")
	var commander := state.commander_of(1)
	assert_eq(state.side_pool(1, TP).current, 6)
	assert_eq(events.size(), 1)
	var e := events[0] as UnitPoolChangedEvent
	assert_eq(e.unit_id, commander.id)
	assert_eq(e.pool_id, TP)
	assert_eq(e.current, 6)


func test_commander_user_pays_its_own_side_cost() -> void:
	var state := _state()
	var cost := AbilityFixtures.pool_cost(TP, 10, PoolCost.Scope.SIDE)
	var commander := state.commander_of(1)
	assert_true(cost.check(state, commander, &"x").is_ok())
	cost.pay(state, commander, &"x")
	assert_eq(state.side_pool(1, TP).current, 0)


func test_own_cost_spends_unit_energy() -> void:
	var state := _state()
	var cost := AbilityFixtures.pool_cost(&"energy", 15)
	var user := state.unit(1)
	var before := user.pools.pool(&"energy").current
	assert_true(cost.check(state, user, &"x").is_ok())
	var events := cost.pay(state, user, &"x")
	assert_eq(user.pools.pool(&"energy").current, before - 15)
	assert_eq((events[0] as UnitPoolChangedEvent).unit_id, user.id)
	assert_eq((events[0] as UnitPoolChangedEvent).current, before - 15)


func test_insufficient_funds_fail_and_change_nothing() -> void:
	var state := _state()
	var user := state.unit(1)
	var side_cost := AbilityFixtures.pool_cost(TP, 11, PoolCost.Scope.SIDE)
	assert_eq(side_cost.check(state, user, &"x").code, Code.NOT_ENOUGH_RESOURCE)
	assert_eq(state.side_pool(1, TP).current, 10)
	var own_cost := AbilityFixtures.pool_cost(&"energy", 21)
	assert_eq(own_cost.check(state, user, &"x").code, Code.NOT_ENOUGH_RESOURCE)
	assert_eq(user.pools.pool(&"energy").current, 20)
	assert_eq(own_cost.pay(state, user, &"x").size(), 0)
	assert_eq(user.pools.pool(&"energy").current, 20)


func test_side_without_a_commander_cannot_pay_a_side_cost() -> void:
	var state := _state()
	var cost := AbilityFixtures.pool_cost(TP, 1, PoolCost.Scope.SIDE)
	var enemy := state.unit(2)
	assert_eq(cost.check(state, enemy, &"x").code, Code.NOT_ENOUGH_RESOURCE)
	assert_eq(cost.pay(state, enemy, &"x").size(), 0)


func test_cooldown_blocks_the_next_n_owner_turns() -> void:
	var state := _state()
	var user := state.unit(1)
	var step := AbilityCooldownStep.new()
	var cost := AbilityFixtures.cooldown(2)
	assert_true(cost.check(state, user, &"shot").is_ok())
	assert_eq(cost.pay(state, user, &"shot").size(), 0)
	assert_eq(user.abilities_state.cooldown(&"shot"), 3)
	assert_eq(cost.check(state, user, &"shot").code, Code.ON_COOLDOWN)
	step.run(state, user)  # owner turn 1
	assert_eq(cost.check(state, user, &"shot").code, Code.ON_COOLDOWN)
	step.run(state, user)  # owner turn 2
	assert_eq(cost.check(state, user, &"shot").code, Code.ON_COOLDOWN)
	step.run(state, user)  # owner turn 3: usable again
	assert_true(cost.check(state, user, &"shot").is_ok())
	assert_eq(user.abilities_state.cooldown(&"shot"), 0)


func test_cooldowns_are_per_ability_and_per_actor() -> void:
	var state := _state()
	var user := state.unit(1)
	AbilityFixtures.cooldown(1).pay(state, user, &"a")
	assert_true(AbilityFixtures.cooldown(1).check(state, user, &"b").is_ok())
	assert_true(AbilityFixtures.cooldown(1).check(state, state.unit(2), &"a").is_ok())
	assert_eq(user.abilities_state.cooling_ids(), [&"a"] as Array[StringName])


func test_services_tick_cooldowns_at_the_start_of_the_owners_turn() -> void:
	var state := _state()
	var services := BattleServices.create_default()
	services.engine.start_battle(state)
	var active_id := state.turns.active_id()
	var other := state.unit(1) if active_id != state.unit(1).id else state.unit(2)
	other.abilities_state.start_cooldown(&"x", 2)
	services.engine.submit(state, EndTurnOrder.new(active_id))
	var after_first := other.abilities_state.cooldown(&"x")
	assert_true(after_first <= 1, "ticked when its turn began")
