extends GutTest
## The look of every terrain on the world map (world-map-view.md §4) and the height rule (§1).

const STYLE := preload("res://client/adventure/world/world_style.tres")

var _rules := AdventureRules.load_default()


func test_every_terrain_has_a_look() -> void:
	for id in _rules.terrain_ids():
		var look := STYLE.look_for(id)
		assert_eq(look.terrain, id, "a look for '%s'" % id)
		assert_gte(STYLE.layer_index(look.ground), 0, "'%s' has the ground layer '%s'" % [id, look.ground])
	assert_eq(STYLE.looks.size(), _rules.terrain_ids().size(), "no look without a terrain")
	assert_gte(STYLE.layer_index(STYLE.fallback.ground), 0)


func test_layers_fit_the_atlas() -> void:
	assert_lte(STYLE.layers.size(), 12)
	var seen := {}
	for layer in STYLE.layers:
		seen[layer] = true
	assert_eq(seen.size(), STYLE.layers.size(), "no layer twice")
	assert_eq(STYLE.layer_index(&"lava"), -1)


func test_only_impassable_terrain_is_not_plain_land() -> void:
	for look in STYLE.looks:
		if look.shape in [TerrainLook.Shape.MOUNTAIN, TerrainLook.Shape.WATER]:
			assert_false(_rules.terrain(look.terrain).passable, look.terrain)
	assert_eq(STYLE.look_for(&"mountain").shape, TerrainLook.Shape.MOUNTAIN)
	assert_eq(STYLE.look_for(&"water").shape, TerrainLook.Shape.WATER)
	assert_eq(STYLE.look_for(AdventureRules.ROAD).shape, TerrainLook.Shape.ROAD)


func test_unknown_terrain_gets_the_fallback_look() -> void:
	assert_eq(STYLE.look_for(&"lava"), STYLE.fallback)


func test_decoration_rules_make_sense() -> void:
	for look in STYLE.looks:
		for rule in look.decor:
			assert_ne(rule.prop, &"", look.terrain)
			assert_between(rule.chance_pct, 1, 100, look.terrain)
			assert_true(rule.count.x >= 1 and rule.count.y >= rule.count.x, look.terrain)
			assert_true(rule.height.x > 0.0 and rule.height.y >= rule.height.x, look.terrain)


func test_height_rule() -> void:
	var hidden_by_one := tan(deg_to_rad(WorldScale.NEAR_PITCH_DEGREES))
	assert_almost_eq(WorldScale.max_height(0.0), hidden_by_one, 1e-5, "on the north edge: hides one tile")
	assert_almost_eq(WorldScale.max_height(2.5), 3.5 * hidden_by_one, 1e-5)


func test_the_camera_matches_the_height_rule() -> void:
	var profile: CameraProfile = load("res://client/camera/profiles/adventure_camera.tres")
	assert_eq(profile.pitch_near_degrees, WorldScale.NEAR_PITCH_DEGREES)
	assert_gte(profile.pitch_far_degrees, profile.pitch_near_degrees)
