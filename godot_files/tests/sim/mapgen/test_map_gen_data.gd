extends GutTest
## Generator data model (procedural-battle-maps.md §3, §8): preset, stamps, request, size classes, results.


func _biome() -> MapGenBiome:
	var b := MapGenBiome.new()
	b.id = &"plains"
	b.open = TerrainDef.create(&"open", true, 1)
	b.rough = TerrainDef.create(&"rough", true, 2)
	b.low_obstacle = TerrainDef.create(&"low_wall", false, 1)
	b.high_obstacle = TerrainDef.create(&"high_wall", false, 1, TerrainDef.Sight.BLOCKS)
	return b


func _preset() -> MapGenPreset:
	var p := MapGenPreset.new()
	p.id = &"test"
	p.size_classes = [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]
	p.lanes = MapGenLanes.new()
	p.chokes = MapGenChokes.new()
	p.constraints = MapGenConstraints.new()
	return p


func _alliances(a: Array) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for x in a:
		out.append(PackedInt32Array(x))
	return out


func _request() -> MapGenRequest:
	var r := MapGenRequest.new()
	r.preset = _preset()
	r.biome = _biome()
	r.alliances = _alliances([[1], [2]])
	r.max_footprint = 1
	r.deploy_area = [4, 4]
	r.size_class = MapSizeClass.SMALL
	return r


func _has(errors: PackedStringArray, fragment: String) -> bool:
	for e in errors:
		if e.contains(fragment):
			return true
	return false


# --- MapSizeClass -----------------------------------------------------------------------------

func test_size_of() -> void:
	assert_eq(MapSizeClass.size_of(MapSizeClass.SMALL), Vector2i(17, 13))
	assert_eq(MapSizeClass.size_of(MapSizeClass.MEDIUM), Vector2i(21, 15))
	assert_eq(MapSizeClass.size_of(MapSizeClass.LARGE), Vector2i(25, 17))


func test_for_area_thresholds() -> void:
	assert_eq(MapSizeClass.for_area(0), MapSizeClass.SMALL)
	assert_eq(MapSizeClass.for_area(20), MapSizeClass.SMALL)
	assert_eq(MapSizeClass.for_area(21), MapSizeClass.MEDIUM)
	assert_eq(MapSizeClass.for_area(40), MapSizeClass.MEDIUM)
	assert_eq(MapSizeClass.for_area(41), MapSizeClass.LARGE)


# --- Preset validation ------------------------------------------------------------------------

func test_valid_preset_has_no_errors() -> void:
	assert_eq(_preset().validate(), PackedStringArray())


func test_percent_sum_above_100() -> void:
	var p := _preset()
	p.fill_weights = {TerrainRole.ROUGH: 60, TerrainRole.LOW_OBSTACLE: 50}
	assert_true(_has(p.validate(), "fill_weights sum to 110"), str(p.validate()))


func test_fill_weight_bad_key_and_range() -> void:
	var p := _preset()
	p.fill_weights = {99: 10, TerrainRole.ROUGH: 120}
	var errors := p.validate()
	assert_true(_has(errors, "fill_weights key 99"), str(errors))
	assert_true(_has(errors, "fill_weights[1]"), str(errors))


func test_inverted_range() -> void:
	var p := _preset()
	p.lanes.count = Vector2i(3, 1)
	assert_true(_has(p.validate(), "lanes.count"), str(p.validate()))


## *Open* carves no lanes (LaneStep: lane_count 0 carves nothing).
func test_zero_lanes_are_valid() -> void:
	var p := _preset()
	p.lanes.count = Vector2i(0, 0)
	assert_eq(p.lanes.validate(), PackedStringArray())
	assert_false(_has(p.validate(), "lanes.count"), str(p.validate()))


## An `on_lane` slot needs lanes: a preset that never carves one could never place it.
func test_on_lane_slot_needs_lanes() -> void:
	var p := _preset()
	p.lanes.count = Vector2i(0, 0)
	p.objectives.append(MapGenObjectiveSlot.create(Vector2i(1, 1), Vector2i(0, 1000), Vector2i(0, 1000), true,
			&"lane"))
	assert_true(_has(p.validate(), "on_lane"), str(p.validate()))
	p.lanes.count = Vector2i(0, 2)
	assert_eq(p.validate(), PackedStringArray(), "a lane count that can be 0 is allowed")
	p.lanes = null
	assert_eq(p.validate(), PackedStringArray(), "the default lanes carve one")


func test_negative_lane_count_is_invalid() -> void:
	var p := _preset()
	p.lanes.count = Vector2i(-1, 1)
	assert_true(_has(p.validate(), "lanes.count"), str(p.validate()))


func test_lane_lateral_validation() -> void:
	var p := _preset()
	p.lanes.lateral = Vector2i(100, 900)
	assert_eq(p.validate(), PackedStringArray())
	for bad in [Vector2i(100, 800), Vector2i(600, 400), Vector2i(-100, 1100)]:
		p.lanes.lateral = bad
		assert_true(_has(p.validate(), "lanes.lateral"), "%s: %s" % [bad, p.validate()])


func test_unsupported_lane_target() -> void:
	var p := _preset()
	p.lanes.target = MapGenLanes.Target.CENTRE
	assert_true(_has(p.validate(), "lane target %s is not supported yet" % MapGenLanes.Target.CENTRE),
			str(p.validate()))


func test_preset_scalar_checks() -> void:
	var p := _preset()
	p.size_classes = []
	p.noise_lattice = 0
	p.smoothing_rounds = -1
	p.max_repair_rounds = -1
	p.max_attempts = 0
	var errors := p.validate()
	assert_true(_has(errors, "size_classes"), str(errors))
	assert_true(_has(errors, "noise_lattice"), str(errors))
	assert_true(_has(errors, "smoothing_rounds"), str(errors))
	assert_true(_has(errors, "max_repair_rounds"), str(errors))
	assert_true(_has(errors, "max_attempts"), str(errors))
	p.size_classes = [7]
	assert_true(_has(p.validate(), "size class 7"))


func test_preset_delegates_to_sub_resources() -> void:
	var p := _preset()
	var rule := MapGenAreaRule.create(Rect2i(900, 0, 200, 100))
	p.keep_open = [rule]
	assert_true(_has(p.validate(), "keep_open[0]"), str(p.validate()))
	p = _preset()
	var f := MapGenFeature.new()
	f.stamp = MapGenStamp.create(&"bad", PackedStringArray(["a"]))
	f.count = Vector2i(1, 1)
	p.features = [f]
	assert_true(_has(p.validate(), "bad"), str(p.validate()))
	p = _preset()
	p.constraints.open_pct = Vector2i(80, 20)
	assert_true(_has(p.validate(), "open_pct"), str(p.validate()))


# --- Stamp ------------------------------------------------------------------------------------

func test_stamp_unknown_character() -> void:
	var s := MapGenStamp.create(&"s", PackedStringArray([".x.", "..."]))
	assert_true(_has(s.validate(), "unknown character 'x'"), str(s.validate()))


func test_stamp_shape_errors() -> void:
	assert_true(_has(MapGenStamp.create(&"s", PackedStringArray()).validate(), "no rows"))
	assert_true(_has(MapGenStamp.create(&"s", PackedStringArray(["..", "."])).validate(), "same length"))


func test_stamp_valid() -> void:
	var s := MapGenStamp.create(&"s", PackedStringArray([".,w", "W~ "]))
	assert_eq(s.validate(), PackedStringArray())


# --- Request ----------------------------------------------------------------------------------

func test_valid_request() -> void:
	assert_eq(_request().validate(), PackedStringArray())


func test_three_alliances() -> void:
	var r := _request()
	r.alliances = _alliances([[1], [2], [3]])
	r.deploy_area = [1, 1, 1]
	assert_true(_has(r.validate(), "exactly 2 alliances"), str(r.validate()))


func test_max_footprint_4() -> void:
	var r := _request()
	r.max_footprint = 4
	assert_true(_has(r.validate(), "max_footprint"), str(r.validate()))


func test_request_other_errors() -> void:
	var r := _request()
	r.alliances = _alliances([[1, 2], [2]])
	r.deploy_area = [0, 4]
	r.size_class = 9
	var errors := r.validate()
	assert_true(_has(errors, "side 2"), str(errors))
	assert_true(_has(errors, "deploy_area"), str(errors))
	assert_true(_has(errors, "size_class"), str(errors))
	r = _request()
	r.alliances = _alliances([[], [2]])
	assert_true(_has(r.validate(), "empty"))
	r = _request()
	r.preset = null
	r.biome = null
	errors = r.validate()
	assert_true(_has(errors, "preset"))
	assert_true(_has(errors, "biome"))


func _demo_footprints() -> Dictionary[int, PackedInt32Array]:
	var scenario: BattleScenarioDef = load("res://data/scenarios/demo_sandbox.tres")
	var rules := RulesData.load_default()
	var out: Dictionary[int, PackedInt32Array] = {}
	for pl in scenario.placements:
		var type: UnitType = rules.unit_types.get_type(pl.unit).value
		var arr: PackedInt32Array = out.get(pl.side, PackedInt32Array())
		arr.append(type.size)
		out[pl.side] = arr
	return out


func test_for_armies_demo() -> void:
	var r := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[1, 2], [3]]), _demo_footprints(), 77)
	assert_eq(r.max_footprint, 1, "magi and assassins are 1x1")
	# Each side: magi noviate 1, assassin 1. Alliance 1+2 has two sides, alliance 3 one.
	assert_eq(r.deploy_area, [4, 2] as Array[int])
	assert_eq(r.size_class, MapSizeClass.SMALL)
	assert_eq(r.seed, 77)
	assert_eq(r.validate(), PackedStringArray())


func test_for_armies_size_class_and_clamp() -> void:
	var fp: Dictionary[int, PackedInt32Array] = {1: PackedInt32Array([3, 3, 3, 3, 3]), 2: PackedInt32Array([1])}
	var r := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[1], [2]]), fp, 1)
	assert_eq(r.deploy_area, [45, 1] as Array[int])
	assert_eq(r.size_class, MapSizeClass.LARGE)
	var p := _preset()
	p.size_classes = [MapSizeClass.SMALL]
	r = MapGenRequest.for_armies(p, _biome(), _alliances([[1], [2]]), fp, 1)
	assert_eq(r.size_class, MapSizeClass.SMALL)
	p.size_classes = [MapSizeClass.SMALL, MapSizeClass.LARGE]
	var fp2: Dictionary[int, PackedInt32Array] = {1: PackedInt32Array([3, 3, 3, 1]), 2: PackedInt32Array([1])}
	r = MapGenRequest.for_armies(p, _biome(), _alliances([[1], [2]]), fp2, 1)
	assert_eq(r.deploy_area[0], 28) # medium wanted; small and large are equally near -> smaller
	assert_eq(r.size_class, MapSizeClass.SMALL)


func test_nearest_allowed_size_class() -> void:
	var all: Array[int] = [MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]
	assert_eq(MapSizeClass.nearest_allowed(MapSizeClass.MEDIUM, all), MapSizeClass.MEDIUM)
	var ends: Array[int] = [MapSizeClass.LARGE, MapSizeClass.SMALL]
	assert_eq(MapSizeClass.nearest_allowed(MapSizeClass.MEDIUM, ends), MapSizeClass.SMALL, "tie -> smaller")
	var large_only: Array[int] = [MapSizeClass.LARGE]
	assert_eq(MapSizeClass.nearest_allowed(MapSizeClass.SMALL, large_only), MapSizeClass.LARGE)
	var none: Array[int] = []
	assert_eq(MapSizeClass.nearest_allowed(MapSizeClass.MEDIUM, none), MapSizeClass.MEDIUM, "no limits")


func test_for_armies_forced_size_class() -> void:
	var fp: Dictionary[int, PackedInt32Array] = {1: PackedInt32Array([1]), 2: PackedInt32Array([1])}
	var auto := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[1], [2]]), fp, 1)
	var auto_explicit := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[1], [2]]), fp, 1,
			MapSizeClass.AUTO)
	assert_eq(auto.size_class, MapSizeClass.SMALL, "a tiny army picks small")
	assert_eq(auto_explicit.size_class, auto.size_class, "AUTO is the default")
	var large := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[1], [2]]), fp, 1, MapSizeClass.LARGE)
	assert_eq(large.size_class, MapSizeClass.LARGE, "a forced class wins over the army size")
	var p := _preset()
	p.size_classes = [MapSizeClass.SMALL, MapSizeClass.MEDIUM]
	var clamped := MapGenRequest.for_armies(p, _biome(), _alliances([[1], [2]]), fp, 1, MapSizeClass.LARGE)
	assert_eq(clamped.size_class, MapSizeClass.MEDIUM, "still clamped to the preset's classes")


func test_simple_request_is_one_stack_per_alliance_at_a_forced_size() -> void:
	var r := MapGenRequest.simple(_preset(), _biome(), MapSizeClass.LARGE, 2, 9)
	assert_eq(r.alliances, [PackedInt32Array([1]), PackedInt32Array([2])] as Array[PackedInt32Array])
	assert_eq(r.deploy_area, [4, 4] as Array[int])
	assert_eq(r.max_footprint, 2)
	assert_eq(r.size_class, MapSizeClass.LARGE, "forced, not derived from the area")
	assert_eq(r.seed, 9)
	assert_eq(r.validate(), PackedStringArray())


# --- Results ----------------------------------------------------------------------------------

func test_metrics_to_dict_is_json_safe() -> void:
	var m := MapMetrics.new()
	m.connected = {2: true, 1: false}
	m.min_cut_cells = [Vector2i(1, 2)]
	m.route_paths = [[Vector2i(0, 0), Vector2i(1, 0)]]
	m.contact_cost = {10: [3, 4], 2: [5]}
	m.site_reachable = {10: true, 2: false}
	m.route_choke_cells = [[Vector2i(3, 4)]]
	m.site_blocked_size = {2: 3}
	m.repairs = ["carve"]
	var expected := '{"connected":{"1":false,"2":true},"front_width":0,"min_cut_cells":[[1,2]],'
	expected += '"routes_small":0,"routes_large":0,"route_choke_widths":[],"route_paths":[[[0,0],[1,0]]],'
	expected += '"route_choke_cells":[[[3,4]]],'
	expected += '"open_pct":0,"rough_pct":0,"blocking_pct":0,"max_sightline":0,'
	expected += '"contact_cost":{"2":[5],"10":[3,4]},"contact_turns":0,"objective_costs":{},'
	expected += '"site_reachable":{"2":false,"10":true},"site_blocked_size":{"2":3},"skipped_site_picks":0,"centre_fallback_site":false,"exposure":[],"zone_capacity_ok":[],'
	expected += '"repairs":["carve"],"attempts":0,"used_fallback":false}'
	# sort_keys off: pins the dictionary's own (numeric) key order.
	assert_eq(JSON.stringify(m.to_dict(), "", false), expected)


func test_null_sub_resources_mean_defaults() -> void:
	var p := MapGenPreset.new()
	p.id = &"bare"
	p.size_classes = [MapSizeClass.SMALL]
	assert_eq(p.validate(), PackedStringArray())
	assert_not_null(p.lanes_or_default())
	assert_same(p.lanes_or_default(), p.lanes_or_default())
	assert_same(p.chokes_or_default(), p.chokes_or_default())
	assert_same(p.constraints_or_default(), p.constraints_or_default())
	assert_eq(p.chokes_or_default().per_lane, 0)
	assert_eq(p.constraints_or_default().min_routes, 1)
	var l := MapGenLanes.new()
	p.lanes = l
	assert_same(p.lanes_or_default(), l)


func test_alliances_sorted() -> void:
	var fp: Dictionary[int, PackedInt32Array] = {1: PackedInt32Array([1]), 2: PackedInt32Array([1]),
			3: PackedInt32Array([1])}
	var r := MapGenRequest.for_armies(_preset(), _biome(), _alliances([[2, 1], [3]]), fp, 1)
	assert_eq(r.alliances[0], PackedInt32Array([1, 2]))
	assert_eq(r.validate(), PackedStringArray())
	r.alliances[0] = PackedInt32Array([2, 1])
	assert_true(_has(r.validate(), "not sorted"), str(r.validate()))


func test_generated_battle_map_to_dict() -> void:
	var g := GeneratedBattleMap.new()
	var types: Array[TerrainDef] = [TerrainDef.create(&"open", true, 1)]
	g.map = BattleMapDef.create(2, 1, types, PackedByteArray([0, 0]))
	g.metrics = MapMetrics.new()
	var site := GeneratedSite.new()
	site.cell = Vector2i(1, 0)
	site.role = &"objective"
	site.reserved = [Vector2i(0, 0)]
	g.sites = [site]
	g.deploy_zones = [{"sides": PackedInt32Array([1]), "cells": [Vector2i(0, 0)]}]
	g.seed = 5
	g.preset_id = &"test"
	var d := g.to_dict()
	assert_eq(d["width"], 2)
	assert_eq(d["terrain"], [&"open", &"open"].map(func(x): return String(x)))
	assert_eq(int(JSON.parse_string(JSON.stringify(d))["seed"]), 5)
	assert_eq(d["symmetry"], MapGenPreset.Symmetry.POINT)
	assert_eq(d["sites"][0]["cell"], [1, 0])
