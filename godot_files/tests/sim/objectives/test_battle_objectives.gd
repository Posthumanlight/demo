extends GutTest
## BattleObjectives: the battle's runtime objective state (docs/design/objectives-and-victory.md §3).

const MAP := ["....", "....", "...."]


func _hold() -> HoldSitesObjective:
	return HoldSitesObjective.create(&"hold", "Hold", 5)


func _destroy() -> DestroyUnitsObjective:
	return DestroyUnitsObjective.create(&"destroy", "Destroy", 10)


func _take() -> TakeSiteObjective:
	return TakeSiteObjective.create(&"take", "Secure {site}", 15)


func _builder() -> BattleBuilder:
	var hold := _hold()
	return BattleBuilder.new().map(MAP) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 2)).unit(3, Vector2i(3, 0)) \
		.alliance([1, 2]) \
		.site(&"b", Vector2i(1, 1), "B").site(&"a", Vector2i(0, 2), "A") \
		.primary(1, hold).primary(2, _destroy()).primary(3, hold) \
		.secondaries([_take()], 2).vp_cap(50).round_limit(6)


func test_state_without_setup_is_empty() -> void:
	var state := BattleBuilder.new().map(MAP).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 2)).build()
	assert_false(state.objectives.has_vp_play())
	assert_eq(state.objectives.vp_cap(), 0)
	assert_eq(state.objectives.round_limit(), 0)
	assert_eq(state.objectives.hand_size(), 0)
	assert_eq(state.objectives.sorted_sites().size(), 0)
	assert_null(state.objectives.primary(1))


func test_factory_builds_one_primary_per_side_ascending() -> void:
	var o := _builder().build().objectives
	assert_true(o.has_vp_play())
	assert_eq(o.primary(1).id, 1)
	assert_eq(o.primary(2).id, 2)
	assert_eq(o.primary(3).id, 3)
	assert_eq(o.primary(2).def_id, &"destroy")
	assert_eq(o.primary(3).side, 3)
	assert_eq(o.primary(1).params, {})
	assert_eq(o.next_mission_id(), 4)
	assert_eq(o.next_mission_id(), 5)
	assert_eq(o.vp_cap(), 50)
	assert_eq(o.round_limit(), 6)
	assert_eq(o.hand_size(), 2)


func test_primary_ids_follow_side_order_not_assignment_order() -> void:
	var b := BattleBuilder.new().map(MAP).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 2)) \
		.primary(2, _destroy()).primary(1, _hold())
	var o := b.build().objectives
	assert_eq(o.primary(1).id, 1)
	assert_eq(o.primary(2).id, 2)


func test_sites_start_unowned_and_sorted() -> void:
	var o := _builder().build().objectives
	var sites := o.sorted_sites()
	assert_eq(sites.size(), 2)
	assert_eq(sites[0].id, &"a")
	assert_eq(sites[1].id, &"b")
	assert_eq(o.owner_side(&"a"), 0)
	assert_eq(o.owner_side(&"b"), 0)
	assert_eq(o.site(&"b").display_name, "B")
	assert_eq(o.site_at(Vector2i(1, 1)).id, &"b")
	assert_null(o.site_at(Vector2i(2, 2)))
	assert_null(o.site(&"zz"))


func test_set_owner() -> void:
	var o := _builder().build().objectives
	o.set_owner(&"a", 2)
	assert_eq(o.owner_side(&"a"), 2)
	assert_eq(o.owner_side(&"b"), 0)
	assert_eq(o.owner_side(&"zz"), 0)


func test_def_lookup() -> void:
	var o := _builder().build().objectives
	assert_eq(o.def(&"hold").id, &"hold")
	assert_eq(o.def(&"take").id, &"take")
	assert_null(o.def(&"nope"))


func test_vp_per_side_and_alliance() -> void:
	var state := _builder().build()
	var o := state.objectives
	o.add_vp(1, 5)
	o.add_vp(2, 10)
	o.add_vp(3, 7)
	o.add_vp(1, 1)
	assert_eq(o.side_vp(1), 6)
	assert_eq(o.side_vp(2), 10)
	assert_eq(o.alliance_vp(state.relations, 1), 16)
	assert_eq(o.alliance_vp(state.relations, 2), 16)
	assert_eq(o.alliance_vp(state.relations, 3), 7)
	var totals := o.alliance_totals(state.relations)
	assert_eq(totals.size(), 2)
	assert_eq(totals[0]["sides"], PackedInt32Array([1, 2]))
	assert_eq(totals[0]["vp"], 16)
	assert_eq(totals[1]["sides"], PackedInt32Array([3]))
	assert_eq(totals[1]["vp"], 7)


func test_hands_in_mission_id_order() -> void:
	var o := _builder().build().objectives
	var m1 := Mission.new()
	m1.id = o.next_mission_id()
	m1.def_id = &"take"
	m1.side = 1
	m1.params = {"site": "a"}
	var m2 := Mission.new()
	m2.id = o.next_mission_id()
	m2.def_id = &"take"
	m2.side = 1
	m2.params = {"site": "b"}
	o.add_to_hand(m2)
	o.add_to_hand(m1)
	var hand := o.hand(1)
	assert_eq(hand.size(), 2)
	assert_eq(hand[0].id, m1.id)
	assert_eq(hand[1].id, m2.id)
	assert_eq(o.hand(2).size(), 0)
	hand.clear()
	assert_eq(o.hand(1).size(), 2, "hand() returns a copy")
	assert_true(o.remove_from_hand(1, m1.id))
	assert_false(o.remove_from_hand(1, m1.id))
	assert_eq(o.hand(1).size(), 1)


func _populated() -> BattleState:
	var state := _builder().build()
	var o := state.objectives
	o.set_owner(&"a", 2)
	o.set_owner(&"b", 3)
	o.add_vp(1, 4)
	o.add_vp(3, 9)
	var m := Mission.new()
	m.id = o.next_mission_id()
	m.def_id = &"take"
	m.side = 2
	m.params = {"site": "a", "n": 3}
	o.add_to_hand(m)
	return state


func test_json_round_trip() -> void:
	var state := _populated()
	var o := state.objectives
	var d := o.to_dict()
	assert_eq(d["v"], 1)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d))
	var result := BattleObjectives.from_dict(parsed, o.setup)
	assert_true(result.is_ok(), str(result.errors))
	var back: BattleObjectives = result.value
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(d))
	assert_eq(back.owner_side(&"a"), 2)
	assert_eq(back.owner_side(&"b"), 3)
	assert_eq(back.side_vp(1), 4)
	assert_eq(back.side_vp(3), 9)
	assert_eq(back.primary(3).def_id, &"hold")
	assert_eq(back.hand(2).size(), 1)
	assert_eq(back.hand(2)[0].params["site"], "a")
	assert_eq(back.next_mission_id(), o.next_mission_id())
	assert_eq(back.alliance_vp(state.relations, 1), o.alliance_vp(state.relations, 1))


func test_from_dict_wrong_version_fails() -> void:
	var o := _builder().build().objectives
	var d := o.to_dict()
	d["v"] = 99
	assert_false(BattleObjectives.from_dict(d, o.setup).is_ok())


func test_mission_round_trip() -> void:
	var m := Mission.new()
	m.id = 7
	m.def_id = &"take"
	m.side = 2
	m.params = {"site": "a"}
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_eq(back.id, 7)
	assert_eq(back.def_id, &"take")
	assert_eq(back.side, 2)
	assert_eq(back.params, {"site": "a"})


func _saved() -> Array:
	var o := _populated().objectives
	return [o, JSON.parse_string(JSON.stringify(o.to_dict()))]


func test_from_dict_fails_on_unknown_saved_site() -> void:
	var pair := _saved()
	pair[1]["sites"].append({"id": "zz", "owner": 1})
	var r := BattleObjectives.from_dict(pair[1], pair[0].setup)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "zz")


func test_from_dict_fails_on_missing_saved_site() -> void:
	var pair := _saved()
	pair[1]["sites"].pop_back()
	var r := BattleObjectives.from_dict(pair[1], pair[0].setup)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "missing site")


func test_from_dict_fails_on_unknown_primary_def() -> void:
	var pair := _saved()
	pair[1]["primaries"][0]["def"] = "nope"
	var r := BattleObjectives.from_dict(pair[1], pair[0].setup)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "nope")


func test_from_dict_fails_on_unknown_hand_def() -> void:
	var pair := _saved()
	pair[1]["hands"][0]["missions"][0]["def"] = "nope"
	var r := BattleObjectives.from_dict(pair[1], pair[0].setup)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "nope")


func test_from_dict_fails_on_hand_side_mismatch() -> void:
	var pair := _saved()
	pair[1]["hands"][0]["side"] = 1
	var r := BattleObjectives.from_dict(pair[1], pair[0].setup)
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "belongs to side")
