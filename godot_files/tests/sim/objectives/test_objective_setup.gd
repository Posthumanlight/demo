extends GutTest
## ObjectiveSetup data and validation (docs/design/objectives-and-victory.md §3).

const MAP := ["....", ".~..", "...."]


func _builder() -> BattleBuilder:
	return BattleBuilder.new().map(MAP).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 2))


func _hold() -> HoldSitesObjective:
	return HoldSitesObjective.create(&"hold", "Hold", 5)


func _destroy() -> DestroyUnitsObjective:
	return DestroyUnitsObjective.create(&"destroy", "Destroy", 10)


func _take() -> TakeSiteObjective:
	return TakeSiteObjective.create(&"take", "Secure {site}", 15)


func _errors(b: BattleBuilder) -> PackedStringArray:
	var result := BattleFactory.from_scenario(b.scenario(), b.rules(), 1)
	assert_false(result.is_ok(), "scenario should be invalid")
	return result.errors


func _has_error(errors: PackedStringArray, part: String) -> bool:
	for e in errors:
		if part in e:
			return true
	return false


func test_valid_setup_builds() -> void:
	var b := _builder().site(&"a", Vector2i(0, 2)).site(&"b", Vector2i(2, 0), "Bravo") \
		.primary(1, _hold()).primary(2, _destroy()).secondaries([_take()], 2).vp_cap(60).round_limit(8)
	var scenario := b.scenario()
	assert_not_null(scenario.objectives)
	assert_eq(scenario.objectives.sites.size(), 2)
	assert_eq(scenario.objectives.sites[1].display_name, "Bravo")
	assert_eq(scenario.objectives.vp_cap, 60)
	assert_eq(scenario.objectives.round_limit, 8)
	assert_not_null(b.build())


func test_same_def_for_several_sides_is_fine() -> void:
	var shared := _hold()
	var state := _builder().primary(1, shared).primary(2, shared).build()
	assert_not_null(state)


func test_scenario_without_objectives_is_unchanged() -> void:
	var b := _builder()
	assert_null(b.scenario().objectives)
	assert_not_null(b.build())


func test_duplicate_site_id() -> void:
	var errors := _errors(_builder().site(&"a", Vector2i(0, 2)).site(&"a", Vector2i(2, 0)))
	assert_true(_has_error(errors, "duplicate site id 'a'"), str(errors))


func test_duplicate_site_cell() -> void:
	var errors := _errors(_builder().site(&"a", Vector2i(0, 2)).site(&"b", Vector2i(0, 2)))
	assert_true(_has_error(errors, "shares cell"), str(errors))


func test_site_on_water() -> void:
	var errors := _errors(_builder().site(&"a", Vector2i(1, 1)))
	assert_true(_has_error(errors, "impassable terrain"), str(errors))


func test_site_out_of_bounds() -> void:
	var errors := _errors(_builder().site(&"a", Vector2i(9, 9)))
	assert_true(_has_error(errors, "out of bounds"), str(errors))


func test_two_primaries_for_one_side() -> void:
	var errors := _errors(_builder().primary(1, _hold()).primary(1, _destroy()))
	assert_true(_has_error(errors, "side 1 has more than one primary"), str(errors))


func test_primary_for_unknown_side() -> void:
	var errors := _errors(_builder().primary(7, _hold()))
	assert_true(_has_error(errors, "side 7"), str(errors))


func test_secondary_def_used_as_primary() -> void:
	var errors := _errors(_builder().primary(1, _take()))
	assert_true(_has_error(errors, "is not a primary objective"), str(errors))


func test_primary_def_in_secondary_pool() -> void:
	var errors := _errors(_builder().secondaries([_hold()]))
	assert_true(_has_error(errors, "is not a secondary objective"), str(errors))


func test_unknown_tag_in_candidate_tags() -> void:
	var tags: Array[StringName] = [&"infantry", &"no_such_tag"]
	var def := DestroyTaggedObjective.create(&"hunt", "Hunt {tag}", 15, tags)
	var errors := _errors(_builder().secondaries([def]))
	assert_true(_has_error(errors, "unknown tag 'no_such_tag'"), str(errors))


func test_tagged_objective_needs_candidate_tags() -> void:
	var def := DestroyTaggedObjective.create(&"hunt", "Hunt", 15, [] as Array[StringName])
	var errors := _errors(_builder().secondaries([def]))
	assert_true(_has_error(errors, "no candidate tags"), str(errors))


func test_vp_must_be_positive() -> void:
	var errors := _errors(_builder().primary(1, HoldSitesObjective.create(&"hold", "Hold", 0)))
	assert_true(_has_error(errors, "vp 0"), str(errors))


func test_empty_def_id() -> void:
	var errors := _errors(_builder().primary(1, HoldSitesObjective.create(&"", "Hold", 5)))
	assert_true(_has_error(errors, "empty id"), str(errors))


func test_two_defs_sharing_an_id() -> void:
	var other := DestroyUnitsObjective.create(&"hold", "Other", 3)
	var errors := _errors(_builder().primary(1, _hold()).primary(2, other))
	assert_true(_has_error(errors, "used by two different definitions"), str(errors))


func test_hand_size_range() -> void:
	assert_true(_has_error(_errors(_builder().secondaries([_take()], 6)), "hand_size 6"))
	assert_true(_has_error(_errors(_builder().secondaries([_take()], -1)), "hand_size -1"))
	assert_not_null(_builder().secondaries([_take()], 0).build())
	assert_not_null(_builder().secondaries([_take()], 5).build())


func test_negative_cap_and_limit() -> void:
	assert_true(_has_error(_errors(_builder().vp_cap(-1)), "vp_cap -1"))
	assert_true(_has_error(_errors(_builder().round_limit(-2)), "round_limit -2"))


func test_describe_fills_params() -> void:
	assert_eq(_take().describe({"site": "A"}), "Secure A")


func test_base_defaults_are_neutral() -> void:
	var d := ObjectiveDef.new()
	assert_eq(d.reacts_to().size(), 0)
	assert_eq(d.on_event(null, null, null), 0)
	assert_eq(d.on_round_end(null, null), 0)
	assert_eq(d.candidates(null, 1).size(), 0)
	assert_true(d.is_possible(null, null))
