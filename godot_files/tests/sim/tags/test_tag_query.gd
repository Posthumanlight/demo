extends GutTest
## Tag queries (docs/design/tags.md §4) over any carrier with has_tag.


func _carrier(tags: Array) -> TagSet:
	var typed: Array[StringName] = []
	typed.assign(tags)
	return TagSet.new(typed)


func _q(all: Array = [], any: Array = [], none: Array = []) -> TagQuery:
	var a: Array[StringName] = []
	a.assign(all)
	var b: Array[StringName] = []
	b.assign(any)
	var c: Array[StringName] = []
	c.assign(none)
	return TagQuery.create(a, b, c)


func test_empty_query_matches_everything() -> void:
	assert_true(_q().matches(_carrier([])))
	assert_true(_q().matches(_carrier([&"infantry"])))


func test_all_needs_every_tag() -> void:
	assert_true(_q([&"infantry", &"human"]).matches(_carrier([&"infantry", &"human", &"veteran"])))
	assert_false(_q([&"infantry", &"human"]).matches(_carrier([&"infantry"])))


func test_any_needs_one_tag() -> void:
	assert_true(_q([], [&"fire", &"lightning"]).matches(_carrier([&"lightning"])))
	assert_false(_q([], [&"fire", &"lightning"]).matches(_carrier([&"frost"])))


func test_none_excludes() -> void:
	# The doc's "living infantry": {all: [infantry], none: [undead]}.
	var living_infantry := _q([&"infantry"], [], [&"undead"])
	assert_true(living_infantry.matches(_carrier([&"infantry"])))
	assert_false(living_infantry.matches(_carrier([&"infantry", &"undead"])))


func test_all_fields_must_match() -> void:
	var q := _q([&"magic"], [&"negative", &"curse"], [&"permanent"])
	assert_true(q.matches(_carrier([&"magic", &"negative"])))
	assert_false(q.matches(_carrier([&"magic"])))
	assert_false(q.matches(_carrier([&"magic", &"negative", &"permanent"])))


func test_null_carrier_never_matches() -> void:
	assert_false(_q().matches(null))


func test_units_match_on_effective_tags() -> void:
	var state := BattleBuilder.new().map(["..."]).unit(1, Vector2i(0, 0), 1, 5, UnitDef.MODE_GROUND,
		[&"titan"]).build()
	assert_true(_q([&"vehicle"]).matches(state.unit(1)), "titan grants walker, which grants vehicle")


func test_validation_reports_unknown_tags() -> void:
	var errors := _q([&"infantry"], [&"dragon"]).validate(TagFixtures.registry())
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "dragon")
