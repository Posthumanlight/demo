extends GutTest
## Objects, guards and stand-in heroes on the world map, at their real size (world-map-view.md §1).

const THEME := preload("res://client/adventure/map_marker_theme.tres")
const LOW := 1e-3

var _rules := AdventureRules.load_default()


func _objects(map: AdventureMapDef, theme := THEME) -> MapObjectView:
	var view: MapObjectView = add_child_autofree(MapObjectView.new())
	view.build(MapPlaces.of_map(map, _rules), theme)
	return view


func _keys() -> Array[StringName]:
	var keys: Array[StringName] = _rules.object_ids()
	keys.append_array([MapMarkerTheme.GUARD, MapMarkerTheme.HERO])
	return keys


## Guards and heroes stand on one tile.
func _footprint(key: StringName) -> Vector2i:
	var def := _rules.object_def(key)
	return def.size if def != null else Vector2i.ONE


func _outside(view: MapObjectView, key: StringName, index: int) -> AABB:
	return view.transform_of(key, index) * MapBlockMeshes.block(THEME.style_for(key), _footprint(key)).get_aabb()


func test_theme_covers_every_object_guard_and_hero() -> void:
	var keys := _keys()
	for key in keys:
		assert_true(THEME.has_style(key), "a look for '%s'" % key)
		assert_ne(THEME.style_for(key).letter, "", key)
	assert_eq(THEME.styles.size(), keys.size(), "no look without an object")
	var looks := {}
	for style in THEME.styles:
		looks[[style.shape, style.letter]] = true
	assert_eq(looks.size(), keys.size(), "no two look the same")


func test_blocks_have_their_real_height() -> void:
	var expected := {&"city": 3.4, &"control_node": 2.0, &"gold_mine": 1.2, &"ironworks": 1.2, &"quarry": 1.2,
			&"market": 1.2, &"watchtower": 1.6, &"storehouse": 1.1, &"mercenary_camp": 1.0, &"village": 0.9,
			&"training_ground": 0.8, &"farm": 0.7, &"treasure_chest": 0.4, &"pile_gold": 0.35, &"pile_metals": 0.35,
			&"pile_materials": 0.35, &"pile_food": 0.35, &"pile_manpower": 0.35, MapMarkerTheme.GUARD: GroundMark.LIFT,
			MapMarkerTheme.HERO: WorldScale.HERO_HEIGHT}
	for key in _keys():
		var box := MapBlockMeshes.block(THEME.style_for(key), _footprint(key)).get_aabb()
		assert_almost_eq(box.end.y, expected[key] as float, LOW, key)
		assert_almost_eq(box.position.y, 0.0, LOW, "%s stands on the ground" % key)
	assert_eq(THEME.style_for(&"city").base_height, 1.3)
	assert_eq(THEME.style_for(&"control_node").base_height, 0.9)


func test_blocks_stay_on_their_footprint() -> void:
	for key in _keys():
		var size := _footprint(key)
		var box := MapBlockMeshes.block(THEME.style_for(key), size).get_aabb()
		assert_true(Rect2(Vector2.ZERO, size).grow(LOW).encloses(
				Rect2(box.position.x, box.position.z, box.size.x, box.size.z)), key)
	var city := MapBlockMeshes.boxes(THEME.style_for(&"city"), Vector2i(5, 5))
	assert_eq(city.size(), 2, "walls and keep")
	assert_gt(city[0].size.x, 4.5)
	assert_between(city[1].size.x, 1.0, 2.5)


func test_every_style_respects_the_height_rule() -> void:
	for key in _keys():
		for box in MapBlockMeshes.boxes(THEME.style_for(key), _footprint(key)):
			assert_lte(box.end.y, WorldScale.max_height(box.position.z), "%s: %s" % [key, box])


func test_objects_stand_on_their_footprint() -> void:
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	# City: 5x5 from (15, 8). Gold mine: 2x1 from (16, 2). Guard on the tile (22, 8).
	for expected: Array in [[&"city", Vector2(17.5, 10.5)], [&"gold_mine", Vector2(17.0, 2.5)],
			[MapMarkerTheme.GUARD, Vector2(22.5, 8.5)]]:
		var middle := _outside(view, expected[0], 0).get_center()
		assert_almost_eq(Vector2(middle.x, middle.z), expected[1] as Vector2, Vector2.ONE * 0.01, expected[0])


func test_counts_match_the_map() -> void:
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	assert_eq([view.count(&"city"), view.count(&"control_node"), view.count(&"gold_mine"),
			view.count(MapMarkerTheme.GUARD), view.count(&"farm")], [1, 3, 1, 1, 0])
	assert_eq(view.get_child_count(), 4 * 2 + 1, "a draw call for the blocks and one for the letters of a kind; one for flat icons")


func test_a_kind_can_be_hidden() -> void:
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	var shown := func() -> int: return view.get_children().filter(func(part: Node3D) -> bool: return part.visible).size()
	view.set_shown(MapMarkerTheme.GUARD, false)
	assert_eq([shown.call(), view.is_shown(MapMarkerTheme.GUARD), view.is_shown(&"city")], [4 * 2, false, true])
	view.update(MapMarkerTheme.GUARD)
	assert_eq(shown.call(), 4 * 2, "also after it was drawn anew")
	view.set_shown(MapMarkerTheme.GUARD, true)
	assert_eq(shown.call(), 4 * 2 + 1)


func test_a_hero_stands_at_every_start_city() -> void:
	var view := _objects(AdventureMapBuilder.crossing_example(_rules))
	assert_eq(view.count(MapMarkerTheme.HERO), 2)
	# Player 1 has no city, so the hero stands at the control node.
	for expected: Array in [[0, Vector2(2.5, 4.5)], [1, Vector2(15.5, 7.5)]]:
		var middle := _outside(view, MapMarkerTheme.HERO, expected[0]).get_center()
		assert_almost_eq(Vector2(middle.x, middle.z), expected[1] as Vector2, Vector2.ONE * 0.01)


func test_blocks_cast_shadows_and_letters_do_not() -> void:
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	for part: GeometryInstance3D in view.get_children():
		assert_eq(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
				String(part.name).begins_with("Blocks"), part.name)


func test_a_model_replaces_the_block() -> void:
	var theme: MapMarkerTheme = THEME.duplicate(true)
	var style := theme.style_for(&"control_node")
	style.model = FakeModel.build({})
	style.height = 1.5
	var view := _objects(AdventureMapBuilder.doc_example(_rules), theme)
	assert_eq(view.count(&"control_node"), 3)
	var models := view.find_children("FakeModel*", "Node3D", true, false)
	assert_eq(models.size(), 3)
	var body: MeshInstance3D = models[0].get_node("Body")
	var box := body.global_transform * body.get_aabb()
	assert_almost_eq(box.size.y, 1.5, LOW, "scaled to its height")
	assert_almost_eq(box.get_center(), Vector3(4.0, 0.75, 3.0), Vector3.ONE * 0.01)


func test_an_icon_replaces_the_letter() -> void:
	var theme: MapMarkerTheme = THEME.duplicate(true)
	var icon := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	theme.style_for(&"city").icon = icon
	var top := _objects(AdventureMapBuilder.doc_example(_rules), theme).top_mesh(&"city")
	assert_is(top, PlaneMesh)
	assert_eq((top.surface_get_material(0) as StandardMaterial3D).albedo_texture, icon)


func test_a_flat_kind_is_one_disc_with_its_icon() -> void:
	var style := THEME.style_for(MapMarkerTheme.GUARD)
	assert_true(style.flat)
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	var icons := view.get_node("Icons_guard") as MultiMeshInstance3D
	var material := icons.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	assert_eq([icons.multimesh.instance_count, material.get_shader_parameter(&"inner")], [1, 0.0])
	assert_same(material.get_shader_parameter(&"icon"), style.icon)
	assert_eq(GroundMark.color_of(icons.multimesh.mesh), style.color)
	assert_null(view.top_mesh(MapMarkerTheme.GUARD), "no letter")
	assert_lte(icons.get_aabb().size.x, 1.0 + 2.0 * GroundMark.MARGIN, "it stays on its tile")


func test_unknown_objects_get_the_fallback_block() -> void:
	assert_false(THEME.has_style(&"spaceship"))
	assert_eq(THEME.style_for(&"spaceship"), THEME.fallback)
	var theme: MapMarkerTheme = THEME.duplicate(true)
	theme.styles.clear()
	var view := _objects(AdventureMapBuilder.doc_example(_rules), theme)
	assert_eq(view.count(&"city"), 1)
	assert_gt(MapBlockMeshes.block(THEME.fallback, Vector2i(5, 5)).get_aabb().size.y, 0.1)


func test_rebuild_replaces_the_old_objects() -> void:
	var view := _objects(AdventureMapBuilder.doc_example(_rules))
	view.build(MapPlaces.of_map(AdventureMapBuilder.crossing_example(_rules), _rules), THEME)
	assert_eq([view.count(&"control_node"), view.count(&"gold_mine"), view.get_child_count()], [1, 0, 3 * 2 + 1])
