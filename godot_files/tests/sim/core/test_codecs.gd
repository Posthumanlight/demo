extends GutTest
## Shared decoding of serialized events and orders (network, replays).

var events := BattleEventCodec.create_default()
var orders := BattleOrderCodec.create_default()


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


## Every concrete subclass of `base` (from the global class list) must be registered in `codec`.
func _assert_all_subclasses_registered(base: StringName, codec: SimTypeCodec) -> void:
	var found := 0
	for info in ProjectSettings.get_global_class_list():
		if info["base"] != base:
			continue
		var constants: Dictionary = load(info["path"]).get_script_constant_map()
		assert_true(constants.has("TYPE"), "%s must define TYPE" % info["class"])
		assert_true(codec.has(constants.get("TYPE", &"")), "%s is not registered in the codec" % info["class"])
		found += 1
	assert_gt(found, 0, "no subclasses of %s found" % base)


func test_every_event_type_is_registered() -> void:
	_assert_all_subclasses_registered(&"BattleEvent", events)


func test_every_order_type_is_registered() -> void:
	_assert_all_subclasses_registered(&"BattleOrder", orders)


func test_decodes_a_mixed_event_list() -> void:
	var originals: Array[BattleEvent] = [
		UnitMovedEvent.new(1, Vector2i(0, 0), [Vector2i(1, 0)]),
		UnitStatsChangedEvent.new(2, [StatIds.ATTACK], PackedInt32Array([6]), PackedInt32Array([9])),
		UnitHealthChangedEvent.new(3, 4, 7),
		AttackEvent.new(1, 3, true),
		DamageDealtEvent.new(1, 3, 65, true, 5, [CombatTags.ATTACK, CombatTags.MELEE]),
		UnitDiedEvent.new(3, 1),
		BattleStartedEvent.new(),
		RoundStartedEvent.new(2, [3, 1, 2]),
		RoundEndedEvent.new(2),
		TurnStartedEvent.new(3, 2),
		TurnEndedEvent.new(3),
		BattleEndedEvent.new(PackedInt32Array([1, 2]), BattleOutcome.REASON_LAST_ALLIANCE),
		UnitPoolChangedEvent.new(4, &"energy", 8),
	]
	var encoded := []
	for e in originals:
		encoded.append(_json(e.to_dict()))
	var r := events.decode_all(encoded)
	assert_true(r.is_ok(), str(r.errors))
	var decoded: Array = r.value
	assert_eq(decoded.size(), originals.size())
	assert_true(decoded[0] is UnitMovedEvent)
	assert_eq((decoded[1] as UnitStatsChangedEvent).new_values, PackedInt32Array([9]))
	assert_eq((decoded[2] as UnitHealthChangedEvent).top_hp, 7)
	assert_true((decoded[3] as AttackEvent).is_melee)
	var dealt := decoded[4] as DamageDealtEvent
	assert_eq(dealt.amount, 65)
	assert_true(dealt.critical)
	assert_eq(dealt.tags, [CombatTags.ATTACK, CombatTags.MELEE])
	assert_eq((decoded[5] as UnitDiedEvent).killer_id, 1)
	assert_eq((decoded[7] as RoundStartedEvent).order, [3, 1, 2])
	assert_eq((decoded[10] as TurnEndedEvent).actor_id, 3)
	assert_eq((decoded[11] as BattleEndedEvent).winner_sides, PackedInt32Array([1, 2]))
	assert_eq((decoded[11] as BattleEndedEvent).reason, BattleOutcome.REASON_LAST_ALLIANCE)
	assert_eq((decoded[12] as UnitPoolChangedEvent).pool_id, &"energy")
	for i in originals.size():
		assert_eq(decoded[i].to_dict(), originals[i].to_dict(), "round trip of %s" % originals[i].event_type())


func test_decodes_an_order() -> void:
	var r := orders.decode(_json(MoveOrder.new(5, [Vector2i(2, 3)]).to_dict()))
	assert_true(r.is_ok(), str(r.errors))
	assert_eq((r.value as MoveOrder).unit_id, 5)


func test_decodes_an_attack_order() -> void:
	var r := orders.decode(_json(AttackOrder.new(2, 7).to_dict()))
	assert_true(r.is_ok(), str(r.errors))
	var attack := r.value as AttackOrder
	assert_eq(attack.unit_id, 2)
	assert_eq(attack.target_id, 7)


func test_event_envelope_round_trips() -> void:
	var event := UnitHealthChangedEvent.new(2, 3, 4)
	event.cause = &"thorns_2"
	event.depth = 3
	var decoded: BattleEvent = events.decode(_json(event.to_dict())).value
	assert_eq(decoded.cause, &"thorns_2")
	assert_eq(decoded.depth, 3)
	var skipped: TriggerSkippedEvent = events.decode(_json(TriggerSkippedEvent.new(&"loop", 9).to_dict())).value
	assert_eq([skipped.trigger_id, skipped.skipped_depth], [&"loop", 9])


func test_end_turn_order_round_trip() -> void:
	var encoded := _json(EndTurnOrder.new(4).to_dict())
	assert_eq(int(encoded["actor"]), 4, "the payload key is \"actor\" (a unit or a commander)")
	assert_false(encoded.has("unit"))
	var r := orders.decode(encoded)
	assert_true(r.is_ok(), str(r.errors))
	assert_eq((r.value as EndTurnOrder).actor, 4)
	assert_eq((r.value as EndTurnOrder).actor_id(), 4)
	assert_eq((r.value as EndTurnOrder).to_dict(), EndTurnOrder.new(4).to_dict())


func test_unknown_type_is_an_error() -> void:
	var r := events.decode({"type": "teleported", "v": BattleEvent.VERSION})
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "teleported")


func test_version_mismatch_is_an_error() -> void:
	var d := UnitHealthChangedEvent.new(1, 1, 1).to_dict()
	d["v"] = BattleEvent.VERSION + 1
	assert_false(events.decode(d).is_ok())


func test_decode_all_reports_the_failing_index() -> void:
	var r := events.decode_all([UnitHealthChangedEvent.new(1, 1, 1).to_dict(), {"type": "nope", "v": 1}])
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "1")
