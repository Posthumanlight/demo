extends GutTest
## What a tap on the world map means (world-map-view.md §5): what you see is what you tap.

const STYLE := preload("res://client/adventure/world/world_style.tres")
const THEME := preload("res://client/adventure/map_marker_theme.tres")

var _rules := AdventureRules.load_default()


func _picker(map: AdventureMapDef) -> WorldPicker:
	return WorldPicker.new(map, MapPlaces.of_map(map, _rules), THEME, TerrainRelief.of(map, STYLE), DecorScatter.new(map, _rules, STYLE))


## A ray from a camera 20 away that looks at `point` from the south, `pitch` degrees below the horizon.
func _pick(picker: WorldPicker, point: Vector3, pitch := WorldScale.NEAR_PITCH_DEGREES) -> Vector2i:
	var to_camera := Vector3(0.0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch)))
	return picker.pick(point + to_camera * 20.0, -to_camera)


## Where that ray would meet flat ground.
func _ground_behind(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x), floori(point.z - point.y / tan(deg_to_rad(WorldScale.NEAR_PITCH_DEGREES))))


func test_tapping_a_tall_keep_selects_the_city() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var top := Vector3(17.5, 3.3, 9.9)  # high on the keep of the city at (15, 8)
	assert_lt(_ground_behind(top).y, 8, "the ground behind it is not the city's")
	assert_eq(map.object_at(_pick(_picker(map), top), _rules).def_id, &"city")


func test_tapping_a_hero_selects_its_tile() -> void:
	var picker := _picker(AdventureMapBuilder.doc_example(_rules))
	assert_eq(_pick(picker, Vector3(17.5, 1.2, 13.5)), Vector2i(17, 13), "the hero's head")


## A flat icon hides nothing: the tile behind it can be tapped.
func test_flat_icons_are_tapped_on_the_ground() -> void:
	var picker := _picker(AdventureMapBuilder.doc_example(_rules))
	assert_eq(_pick(picker, Vector3(22.5, 0.0, 8.5)), Vector2i(22, 8))
	assert_eq(_pick(picker, Vector3(22.5, 0.9, 8.5)), _ground_behind(Vector3(22.5, 0.9, 8.5)))


## Whoever draws a kind differently says so.
func test_a_kind_can_be_tapped_in_another_shape() -> void:
	var picker := _picker(AdventureMapBuilder.doc_example(_rules))
	picker.set_kind(MapMarkerTheme.GUARD, [Rect2i(22, 8, 1, 1)] as Array[Rect2i], THEME.style_for(MapMarkerTheme.HERO))
	assert_eq(_pick(picker, Vector3(22.5, 0.9, 8.5)), Vector2i(22, 8), "a guard's figure, by its head")


func test_tapping_a_slope_selects_the_mountain() -> void:
	var rows: Array[String] = ["..........", "..........", "..........", "..^^^^^^..", "..^^^^^^..", "..^^^^^^..", ".........."]
	var map := AdventureMapBuilder.new(_rules).features(rows).build()
	var relief := TerrainRelief.of(map, STYLE)
	var picker := WorldPicker.new(map, MapPlaces.of_map(map, _rules), THEME, relief, DecorScatter.new(map, _rules, STYLE))
	var tapped := 0
	for x in range(3, 7):
		# Close to the highest point of the column.
		var top := Vector3(x + 0.5, 0.0, 4.0)
		for z in range(12, 24):
			var height := relief.height_at(Vector2(x + 0.5, z / 4.0))
			if height > top.y:
				top = Vector3(x + 0.5, height, z / 4.0)
		top.y -= 0.15  # on the slope, not on the very tip
		tapped += int(_ground_behind(top).y < 3)
		assert_eq(map.terrain_id_at(_pick(picker, top)), &"mountain", "column %d" % x)
	assert_gt(tapped, 0, "some of the ground behind is walkable")


func test_a_mountain_hides_what_is_behind_it() -> void:
	var rows: Array[String] = ["..........", "..........", ".^^^^^^^^.", ".^^^^^^^^.", ".^^^^^^^^.", ".........."]
	var map := AdventureMapBuilder.new(_rules).features(rows).territories(["AAAAAAAAAA", "AAAAAAAAAA", "A        A",
			"A        A", "A        A", "AAAAAAAAAA"]).region(&"home", "A").object(&"pile_gold", Vector2i(4, 1)).build()
	var relief := TerrainRelief.of(map, STYLE)
	var picker := WorldPicker.new(map, MapPlaces.of_map(map, _rules), THEME, relief, DecorScatter.new(map, _rules, STYLE))
	var ridge := Vector3(4.5, relief.height_at(Vector2(4.5, 3.5)) - 0.05, 3.5)
	assert_eq(map.terrain_id_at(_pick(picker, ridge)), &"mountain")
	assert_eq(_pick(picker, Vector3(4.5, 0.3, 1.5), 89.0), Vector2i(4, 1), "seen from above it is free")


## A barrier two rows deep with open land around it.
func _barrier(mark: String) -> AdventureMapDef:
	var rows: Array[String] = ["..........", "..........", "..........", "..MMMMMM..", "..MMMMMM..", ".........."]
	for i in rows.size():
		rows[i] = rows[i].replace("M", mark)
	return AdventureMapBuilder.new(_rules).features(rows).build()


## A point on the highest triangle of every such prop in the barrier's back row.
func _tips(map: AdventureMapDef, prop: StringName) -> Array[Vector3]:
	var faces := PropLibrary.mesh(prop).get_faces()
	var tip := Vector3.ZERO
	for i in range(0, faces.size(), 3):
		var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		if middle.y > tip.y:
			tip = middle
	var out: Array[Vector3] = []
	for place: Transform3D in DecorScatter.new(map, _rules, STYLE).place(Rect2i(0, 3, map.size.x, 1)).get(prop, []):
		out.append(place * tip)
	return out


func _assert_tips_mean(map: AdventureMapDef, prop: StringName, terrain: StringName) -> void:
	var picker := _picker(map)
	var tips := _tips(map, prop)
	assert_gt(tips.size(), 2, "%s stands there" % prop)
	var in_front_of_land := 0
	for tip in tips:
		in_front_of_land += int(_ground_behind(tip).y < 3)
		assert_eq(map.terrain_id_at(_pick(picker, tip)), terrain, "%s at %s" % [prop, tip])
	assert_gt(in_front_of_land, 0, "some of the ground behind is walkable")


func test_tapping_a_tree_selects_the_forest() -> void:
	_assert_tips_mean(_barrier("f"), &"conifer", &"dense_forest")


func test_tapping_a_ruin_selects_the_ruins() -> void:
	_assert_tips_mean(_barrier("r"), &"ruin_wall", &"ruins")
	_assert_tips_mean(_barrier("r"), &"ruin_column", &"ruins")


func test_ground_seen_between_trees_is_still_picked() -> void:
	var picker := _picker(_barrier("f"))
	var seen := 0
	for i in range(0, 60):
		var x := 2.05 + i * 0.1
		assert_eq(_pick(picker, Vector3(x, 0.0, 2.05)), Vector2i(floori(x), 2), "over the tree tops at %.2f" % x)
		seen += int(_pick(picker, Vector3(x, 0.0, 2.6)).y == 2)
	assert_between(seen, 10, 50, "closer to the trees some of it is hidden, and some is seen between them")


func test_open_ground_is_picked_exactly() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var picker := _picker(map)
	var relief := TerrainRelief.of(map, STYLE)
	var wrong := []
	for y in map.size.y:
		for x in map.size.x:
			var cell := Vector2i(x, y)
			# Tiles that something in front of them hides are tested above.
			var hidden := map.object_at(cell + Vector2i.DOWN, _rules) != null or map.guard_at(cell + Vector2i.DOWN) != null \
					or not relief.is_flat(cell + Vector2i.DOWN) or cell + Vector2i.DOWN == Vector2i(17, 13)
			if relief.is_flat(cell) and map.object_at(cell, _rules) == null and not hidden:
				if _pick(picker, Vector3(x + 0.5, 0.0, y + 0.5)) != cell:
					wrong.append(cell)
	assert_eq(wrong, [])


func test_scenery_outside_the_map_is_no_cell() -> void:
	var map := AdventureMapBuilder.doc_example(_rules)
	var picker := _picker(map)
	for point: Vector3 in [Vector3(-2, 0, 5), Vector3(30, 0, 5), Vector3(5, 0, -3), Vector3(5, 0, 18.5)]:
		assert_eq(_pick(picker, point), CellPicker.NO_CELL, "%s" % point)
	assert_eq(picker.pick(Vector3(5, 10, 5), Vector3.UP), CellPicker.NO_CELL, "into the sky")
	assert_eq(picker.pick(Vector3(5, 10, 5), Vector3.FORWARD), CellPicker.NO_CELL, "along the horizon")
