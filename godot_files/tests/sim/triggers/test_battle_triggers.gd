extends GutTest
## Trigger rules belong to the battle (conditions-and-events.md §4.6): specs in BattleState.triggers, kinds
## registered on the services, installed with validation, serializable, never shared between battles.
## Units: 1 (side 1, speed 9, 10 x attack 2), 2 (side 2, speed 5, 5 x hp 50, attack 4).

var services: BattleServices


func before_each() -> void:
	services = BattleServices.create_default()
	services.trigger_kinds.register(&"thorns", _ThornsKind.new())


func _battle(random_seed: int = 1) -> BattleState:
	return BattleBuilder.new().with_seed(random_seed).map(["......"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2, StatIds.SPEED: 9, StatIds.HP: 50, StatIds.CRIT_CHANCE: 50}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 50, StatIds.SPEED: 5, StatIds.ATTACK: 4, StatIds.CRIT_CHANCE: 50}).count(5) \
		.build()


func _thorns(owner_id: int, percent: int = 100) -> TriggerRuleSpec:
	return TriggerRuleSpec.new(StringName("thorns_%d" % owner_id), &"thorns", owner_id, {"percent": percent})


func _hits(events: Array[BattleEvent]) -> Array[DamageDealtEvent]:
	var out: Array[DamageDealtEvent] = []
	for e in events:
		if e is DamageDealtEvent:
			out.append(e)
	return out


func test_install_adds_the_spec_to_the_battle() -> void:
	var state := _battle()
	var result := services.trigger_kinds.install(state, _thorns(2))
	assert_true(result.is_ok(), str(result.errors))
	assert_eq(state.triggers.specs().size(), 1)
	assert_eq(state.triggers.specs()[0].id, &"thorns_2")


func test_install_rejects_unknown_kinds_and_bad_params() -> void:
	var state := _battle()
	var unknown := services.trigger_kinds.install(state, TriggerRuleSpec.new(&"x", &"no_such_kind"))
	assert_false(unknown.is_ok())
	assert_string_contains(unknown.errors[0], "unknown kind 'no_such_kind'")
	var bad := services.trigger_kinds.install(state, _thorns(2, 0))
	assert_false(bad.is_ok())
	assert_string_contains(bad.errors[0], "percent")
	var no_id := services.trigger_kinds.install(state, TriggerRuleSpec.new(&"", &"thorns"))
	assert_false(no_id.is_ok())
	assert_true(state.triggers.is_empty(), "nothing invalid was added")


func test_sequences_follow_installation_and_survive_removal() -> void:
	var state := _battle()
	services.trigger_kinds.install(state, _thorns(1))
	services.trigger_kinds.install(state, _thorns(2))
	assert_true(state.triggers.remove(&"thorns_1"))
	assert_false(state.triggers.remove(&"thorns_1"))
	services.trigger_kinds.install(state, _thorns(3))
	var seqs := []
	for spec in state.triggers.specs():
		seqs.append(spec.sequence)
	assert_eq(seqs, [1, 2])


func test_built_rules_carry_the_spec_identity() -> void:
	var spec := _thorns(2)
	spec.sequence = 7
	var rules := services.trigger_kinds.build(spec)
	assert_eq(rules.size(), 1)
	assert_eq([rules[0].id, rules[0].owner_id, rules[0].sequence], [&"thorns_2", 2, 7])


func test_round_trips_through_json() -> void:
	var state := _battle()
	services.trigger_kinds.install(state, _thorns(2, 50))
	services.trigger_kinds.install(state, _thorns(1))
	var json := JSON.stringify(state.triggers.to_dict())
	var decoded := BattleTriggers.from_dict(JSON.parse_string(json))
	assert_true(decoded.is_ok(), str(decoded.errors))
	var triggers: BattleTriggers = decoded.value
	assert_eq(JSON.parse_string(JSON.stringify(triggers.to_dict())), JSON.parse_string(json))
	assert_eq(services.trigger_kinds.validate_all(triggers), PackedStringArray())
	assert_eq(int(triggers.specs()[0].params["percent"]), 50)


func test_decoding_rejects_other_versions_and_validate_all_finds_unknown_kinds() -> void:
	assert_false(BattleTriggers.from_dict({"v": 99, "rules": []}).is_ok())
	var decoded := BattleTriggers.from_dict({"v": BattleTriggers.VERSION, "next_seq": 1,
		"rules": [{"id": "x", "kind": "gone", "owner": 0, "params": {}, "seq": 0}]})
	assert_true(decoded.is_ok())
	assert_eq(services.trigger_kinds.validate_all(decoded.value).size(), 1)


func test_battles_sharing_services_never_share_rules() -> void:
	var with_thorns := _battle()
	var without := _battle()
	services.trigger_kinds.install(with_thorns, _thorns(2))
	var source := without.unit(1)
	var request := DamageRequest.for_attack(source, without.unit(2), BasicAttack.profile_for(source))
	var events := services.dispatcher.process(without, services.damage.deal(without, request))
	assert_eq(_hits(events).size(), 1, "unit 2 of the other battle has no thorns")
	source = with_thorns.unit(1)
	request = DamageRequest.for_attack(source, with_thorns.unit(2), BasicAttack.profile_for(source))
	events = services.dispatcher.process(with_thorns, services.damage.deal(with_thorns, request))
	assert_eq(_hits(events).size(), 2, "the hit and the reflected hit")


func test_a_battle_rebuilt_from_its_saved_rules_replays_identically() -> void:
	var original := _battle(42)
	services.trigger_kinds.install(original, _thorns(2, 50))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(original.triggers.to_dict()))
	var first := _play(original, services)

	var other_services := BattleServices.create_default()  # a server process restart: same code, new objects
	other_services.trigger_kinds.register(&"thorns", _ThornsKind.new())
	var rebuilt := _battle(42)
	rebuilt.triggers = BattleTriggers.from_dict(saved).value
	assert_eq(_play(rebuilt, other_services), first)


func _play(state: BattleState, s: BattleServices) -> Array:
	var out := []
	for e in s.engine.start_battle(state):
		out.append(e.to_dict())
	for order: BattleOrder in [AttackOrder.new(1, 2), AttackOrder.new(2, 1), AttackOrder.new(1, 2)]:
		var r := s.engine.submit(state, order)
		assert_true(r.is_ok(), r.message)
		for e in r.events:
			out.append(e.to_dict())
	return out


## Reflects `percent` % of its owner's attack back at whoever hit the owner.
class _ThornsKind:
	extends TriggerRuleKind

	func build(spec: TriggerRuleSpec) -> Array[TriggerRule]:
		return [TriggerListener.new(&"", DamageDealtEvent.TYPE, _Reflect.new(int(spec.params["percent"])),
			TriggerRule.NO_OWNER, _OwnerWasHit.new())]

	func validate(params: Dictionary) -> PackedStringArray:
		if int(params.get("percent", 0)) <= 0:
			return PackedStringArray(["percent must be > 0"])
		return PackedStringArray()


class _OwnerWasHit:
	extends Condition

	func is_met(context: ConditionContext) -> bool:
		return context.self_holder != null and context.target == context.self_holder


class _Reflect:
	extends TriggerAction

	var percent: int

	func _init(p_percent: int) -> void:
		percent = p_percent

	func run(state: BattleState, context: ConditionContext, services: TriggerServices) -> Array[BattleEvent]:
		var request := DamageRequest.new(context.self_holder, context.source)
		request.percent = percent
		return services.damage.deal(state, request)
