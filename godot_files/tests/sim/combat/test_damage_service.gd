extends GutTest
## Applying damage: crit rolls, health, events and death (docs/design/attacks-and-damage.md §4, §6).

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()


func _duel(source_stats: Dictionary, target_stats: Dictionary, target_count := 5) -> BattleState:
	return BattleBuilder.new().map(["...", "..."]) \
		.unit(1, Vector2i(0, 0)).with_stats(source_stats).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats(target_stats).count(target_count).build()


func _deal(state: BattleState) -> Array[BattleEvent]:
	var source := state.unit(1)
	return services.damage.deal(state, DamageRequest.for_attack(source, state.unit(2), BasicAttack.profile_for(source)))


func _types(events: Array[BattleEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in events:
		out.append(e.event_type())
	return out


func test_damage_to_a_corpse_does_nothing() -> void:
	var state := _duel({StatIds.ATTACK: 100, StatIds.CRIT_CHANCE: 50}, {StatIds.HP: 1})
	var source := state.unit(1)
	var target := state.unit(2)
	_deal(state)
	assert_null(state.unit(2), "the first hit kills")
	var rng := state.random.to_dict()
	var events := services.damage.deal(state, DamageRequest.for_attack(source, target, BasicAttack.profile_for(source)))
	assert_eq(events.size(), 0, "no damage_dealt, no second unit_died")
	assert_eq(state.random.to_dict(), rng, "no crit roll for a skipped hit")
	assert_eq(target.health.count, 0)


func test_dead_source_can_still_deal_damage() -> void:
	var state := _duel({StatIds.ATTACK: 1}, {StatIds.HP: 100})
	var source := state.unit(1)
	source.health.take_damage(100000, source.stats.value(StatIds.HP))
	state.kill_unit(source)
	var events := services.damage.deal(state, DamageRequest.new(source, state.unit(2)))
	assert_eq(_types(events), [DamageDealtEvent.TYPE, UnitHealthChangedEvent.TYPE] as Array[StringName],
		"death-burst style damage from a corpse is legitimate")


func test_zero_crit_chance_never_rolls() -> void:
	var state := _duel({StatIds.ATTACK: 1, StatIds.CRIT_CHANCE: 0}, {StatIds.HP: 100})
	var dealt := _deal(state)[0] as DamageDealtEvent
	assert_false(dealt.critical)
	assert_eq(state.random.draws, 0)


func test_full_crit_chance_always_crits_without_rolling() -> void:
	var state := _duel({StatIds.ATTACK: 1, StatIds.CRIT_CHANCE: 100}, {StatIds.HP: 100})
	var dealt := _deal(state)[0] as DamageDealtEvent
	assert_true(dealt.critical)
	assert_eq(dealt.amount, 15, "10 x 150 %")
	assert_eq(state.random.draws, 0)


func test_partial_crit_chance_rolls_once_per_application() -> void:
	var state := _duel({StatIds.ATTACK: 1, StatIds.CRIT_CHANCE: 50}, {StatIds.HP: 1000})
	_deal(state)
	assert_eq(state.random.draws, 1)
	_deal(state)
	assert_eq(state.random.draws, 2)


func test_damage_reduces_the_stack_and_reports_it() -> void:
	var state := _duel({StatIds.ATTACK: 2}, {StatIds.HP: 6}, 5)  # 20 damage into 30 HP
	var events := _deal(state)
	assert_eq(_types(events), [DamageDealtEvent.TYPE, UnitHealthChangedEvent.TYPE])
	var dealt := events[0] as DamageDealtEvent
	assert_eq(dealt.source_id, 1)
	assert_eq(dealt.target_id, 2)
	assert_eq(dealt.amount, 20)
	assert_eq(dealt.killed, 3)
	assert_eq(dealt.tags, [CombatTags.ATTACK, CombatTags.MELEE])
	var health := events[1] as UnitHealthChangedEvent
	assert_eq(health.count, 2)
	assert_eq(health.top_hp, 4)
	assert_eq(state.unit(2).health.count, 2)


func test_lethal_damage_kills_the_stack() -> void:
	var state := _duel({StatIds.ATTACK: 10}, {StatIds.HP: 5}, 3)  # 100 damage into 15 HP
	var events := _deal(state)
	assert_eq(_types(events), [DamageDealtEvent.TYPE, UnitHealthChangedEvent.TYPE, UnitDiedEvent.TYPE])
	assert_eq((events[0] as DamageDealtEvent).killed, 3, "overkill kills exactly the stack")
	var died := events[2] as UnitDiedEvent
	assert_eq(died.unit_id, 2)
	assert_eq(died.killer_id, 1)


func test_dead_stack_leaves_the_grid_and_becomes_a_corpse() -> void:
	var state := _duel({StatIds.ATTACK: 10}, {StatIds.HP: 5}, 3)
	_deal(state)
	assert_null(state.unit(2))
	assert_false(state.sorted_unit_ids().has(2))
	assert_eq(state.occupancy.unit_at(Vector2i(1, 0)), OccupancyMap.EMPTY)
	var corpse := state.corpse(2)
	assert_not_null(corpse)
	assert_eq(corpse.anchor, Vector2i(1, 0))
	assert_eq(corpse.side, 2)
	assert_eq(corpse.health.starting_count, 3)
	assert_eq(state.sorted_corpses(), [corpse])


func test_dead_stacks_cells_are_free_for_movement_at_once() -> void:
	var state := _duel({StatIds.ATTACK: 10}, {StatIds.HP: 5}, 3)
	_deal(state)
	var reach := services.pathfinder.reachable(state, state.unit(1))
	assert_true(reach.can_stop_at(Vector2i(1, 0)))
	assert_true(services.processor.process(state, MoveOrder.new(1, [Vector2i(1, 0)])).is_ok())


func test_commander_source_deals_damage_without_crit() -> void:
	var state := BattleBuilder.new().map([".."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(1, 0)).commander(1).build()
	var commander := state.commander_of(1)
	var draws_before := state.random.to_dict()
	var events := services.damage.deal(state, DamageRequest.from_formula(commander, state.unit(2), 10, null))
	var dealt := events[0] as DamageDealtEvent
	assert_eq(dealt.source_id, commander.id)
	assert_false(dealt.critical)
	assert_gt(dealt.amount, 0)
	assert_eq(state.random.to_dict(), draws_before, "no RNG draw")
