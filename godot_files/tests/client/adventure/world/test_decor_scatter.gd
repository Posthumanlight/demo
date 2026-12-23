extends GutTest
## Trees, bushes, rocks and ruins on the world map (world-map-view.md §4): worked out from the map's seed, never in the
## way of anything.

const STYLE := preload("res://client/adventure/world/world_style.tres")

var _rules := AdventureRules.load_default()
var _generated: AdventureMapDef


func before_all() -> void:
	_generated = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)).value.map


func after_all() -> void:
	_generated = null


func _whole(map: AdventureMapDef) -> Rect2i:
	return Rect2i(Vector2i.ZERO, map.size)


func _place(map: AdventureMapDef, area: Rect2i) -> Dictionary:
	return DecorScatter.new(map, _rules, STYLE).place(area)


func _drawn(rows: Array[String], palette: Dictionary) -> AdventureMapDef:
	var map := AdventureMapDef.new()
	map.size = Vector2i(rows[0].length(), rows.size())
	map.seed = 7
	for mark: String in palette:
		map.terrain_ids.append(palette[mark])
	for row in rows:
		for mark in row:
			map.terrain.append(palette.keys().find(mark))
			map.territory.append(AdventureMapDef.NO_TERRITORY)
	return map


## Every prop as [id, transform], in no particular order.
func _all(placed: Dictionary) -> Array:
	var out := []
	for prop: StringName in placed:
		for at: Transform3D in placed[prop]:
			out.append([prop, at])
	return out


func _tile_of(at: Transform3D) -> Vector2i:
	return Vector2i(floori(at.origin.x), floori(at.origin.z))


func test_same_map_same_decoration() -> void:
	var first := _place(_generated, _whole(_generated))
	assert_gt(_all(first).size(), 500)
	assert_eq(first, _place(_generated, _whole(_generated)))
	var rows: Array[String] = ["......", "......", "......"]
	var other := _drawn(rows, {".": &"rough"})
	var before := _place(other, _whole(other))
	other.seed = 8
	assert_ne(before, _place(other, _whole(other)))


func test_chunks_add_up_to_the_whole_map() -> void:
	var half := _generated.size / 2
	var parts := []
	for y: int in [0, half.y]:
		for x: int in [0, half.x]:
			parts.append_array(_all(_place(_generated, Rect2i(Vector2i(x, y), half))))
	var whole := _all(_place(_generated, _whole(_generated)))
	assert_eq(parts.size(), whole.size())
	var found := {}
	for prop in parts:
		found[prop] = true
	assert_eq(whole.filter(func(prop: Array) -> bool: return not found.has(prop)), [], "the same props")


func test_reserved_tiles_stay_empty() -> void:
	var reserved := {}
	for item in _generated.objects:
		var def := _rules.object_def(item.def_id)
		reserved[def.entrance_cell(item.anchor)] = "visit tile"
		for y in def.size.y:
			for x in def.size.x:
				reserved[item.anchor + Vector2i(x, y)] = "footprint"
	for guard in _generated.guards:
		reserved[guard.cell] = "guard"
	for link in _generated.links:
		for cell in link.cells:
			reserved[cell] = "crossing"
	for y in _generated.size.y:
		for x in _generated.size.x:
			if _generated.terrain_id_at(Vector2i(x, y)) == AdventureRules.ROAD:
				reserved[Vector2i(x, y)] = "road"
	var wrong := []
	for prop in _all(_place(_generated, _whole(_generated))):
		if reserved.has(_tile_of(prop[1])):
			wrong.append([prop[0], _tile_of(prop[1]), reserved[_tile_of(prop[1])]])
	assert_eq(wrong, [])


func test_props_follow_their_rules() -> void:
	var wrong := 0
	for prop in _all(_place(_generated, _whole(_generated))):
		var at: Transform3D = prop[1]
		var look := STYLE.look_for(_generated.terrain_id_at(_tile_of(at)))
		var rules := look.decor.filter(func(rule: DecorRule) -> bool: return rule.prop == prop[0])
		var height := at.basis.y.length()
		wrong += int(rules.is_empty() or height < rules[0].height.x - 1e-4 or height > rules[0].height.y + 1e-4)
		wrong += int(at.origin.y != 0.0)
	assert_eq(wrong, 0)


func test_props_stay_on_their_tile() -> void:
	var closest := 1.0
	for prop in _all(_place(_generated, _whole(_generated))):
		var at: Vector3 = prop[1].origin
		closest = minf(closest, minf(minf(fposmod(at.x, 1.0), 1.0 - fposmod(at.x, 1.0)),
				minf(fposmod(at.z, 1.0), 1.0 - fposmod(at.z, 1.0))))
	assert_gte(closest, 0.09, "distance from the tile's edge")


func test_trees_on_open_land_leave_the_middle_free() -> void:
	var rows: Array[String] = ["ffffffff", "ffffffff", "ffffffff"]
	var map := _drawn(rows, {"f": &"forest"})
	var trees: Array = _place(map, _whole(map))[&"broadleaf"]
	assert_between(trees.size(), 24 * 2, 24 * 3)
	for at: Transform3D in trees:
		var tile := _tile_of(at)
		assert_gt(Vector2(at.origin.x, at.origin.z).distance_to(Vector2(tile) + Vector2(0.5, 0.5)), 0.28)


func test_walkable_tiles_have_only_low_props() -> void:
	for look in STYLE.looks:
		if _rules.terrain(look.terrain).passable:
			for rule in look.decor:
				assert_lte(rule.height.y, 0.9, "%s on %s" % [rule.prop, look.terrain])


func test_dense_forest_is_full() -> void:
	var rows: Array[String] = ["dddddd", "dddddd", "dddddd", "dddddd"]
	var map := _drawn(rows, {"d": &"dense_forest"})
	var per_tile := {}
	for at: Transform3D in _place(map, _whole(map))[&"conifer"]:
		per_tile[_tile_of(at)] = per_tile.get(_tile_of(at), 0) + 1
	assert_eq(per_tile.size(), 24)
	for tile: Vector2i in per_tile:
		assert_between(per_tile[tile], 4, 5)


func test_view_makes_one_mesh_group_per_prop_and_chunk() -> void:
	var rows: Array[String] = []
	for y in 4:
		rows.append("d".repeat(40) + "g".repeat(30))
	var map := _drawn(rows, {"d": &"dense_forest", "g": &"rough"})
	var scatter := DecorScatter.new(map, _rules, STYLE)
	var view: DecorView = add_child_autofree(DecorView.new())
	view.build(scatter, map.size)
	var shadows := {}
	var shown := 0
	for part: MultiMeshInstance3D in view.get_children():
		shown += part.multimesh.instance_count
		shadows[part.get_meta(&"prop")] = part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	assert_eq(shown, _all(scatter.place(_whole(map))).size())
	# Chunks of 32: conifers in 2, rocks and bushes in 2.
	assert_eq(view.get_child_count(), 2 + 2 * 2)
	assert_eq([shadows[&"conifer"], shadows[&"rock"], shadows[&"bush"]], [true, false, false], "low props cast none")
	view.build(scatter, Vector2i(32, 4))
	assert_eq(view.get_child_count(), 1, "a rebuild replaces everything")
