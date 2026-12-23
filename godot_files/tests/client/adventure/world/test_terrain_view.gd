extends GutTest
## The land on screen (world-map-view.md §4): the picture the ground shader reads, the chunks and the texture.

const STYLE := preload("res://client/adventure/world/world_style.tres")
const ATLAS := "res://assets/world/ground/ground_layers.png"
const MARGIN := TerrainRelief.MARGIN

var _rules := AdventureRules.load_default()


func _drawn(rows: Array[String]) -> AdventureMapDef:
	return AdventureMapBuilder.new(_rules).features(rows).build()


func _view(map: AdventureMapDef) -> TerrainView:
	var view: TerrainView = add_child_autofree(TerrainView.new())
	view.build(map, _rules, STYLE, TerrainRelief.of(map, STYLE))
	return view


## What the map is drawn with now: the visible meshes that can be seen (not only their shadow).
func _shown(view: TerrainView) -> Array:
	return view.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool:
		return part.is_visible_in_tree() \
				and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _shadows(view: TerrainView) -> int:
	return view.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool:
		return part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY).size()


func _covered(parts: Array) -> Rect2:
	var out := Rect2()
	for part: MeshInstance3D in parts:
		var box := part.get_aabb()
		var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = flat if out.size == Vector2.ZERO else out.merge(flat)
	return out


func test_depth_inside_a_shape() -> void:
	var mask := PackedByteArray()
	for mark in "......" + ".###.." + ".###.." + ".###.." + ".....#":
		mask.append(int(mark == "#"))
	var depth := TileDepth.inside(Vector2i(6, 5), mask)
	assert_eq([depth[0], depth[7], depth[14], depth[29]], [0.0, 1.0, 2.0, 1.0])
	mask.fill(1)
	assert_eq(TileDepth.inside(Vector2i(6, 5), mask)[14], 0.0, "no outside at all")


func test_tiles_image_encodes_layer_and_road() -> void:
	var image := TerrainTiles.image(AdventureMapBuilder.doc_example(_rules), _rules, STYLE)
	assert_eq(image.get_size(), Vector2i(24, 16))
	assert_eq(image.get_pixel(1, 1), Color8(STYLE.layer_index(&"grass"), 0, 0))
	assert_eq(image.get_pixel(0, 0), Color8(STYLE.layer_index(&"rock"), 0, 0))
	assert_eq(image.get_pixel(4, 6), Color8(STYLE.layer_index(&"grass"), 255, 0), "the road lies on its region's land")


func test_tiles_image_encodes_water_depth() -> void:
	var image := TerrainTiles.image(_drawn(["......", ".~~~..", ".~~~..", ".~~~..", "......"]), _rules, STYLE)
	assert_eq(image.get_pixel(1, 1), Color8(STYLE.layer_index(&"riverbed"), 0, 64), "1 tile from the shore")
	assert_eq(image.get_pixel(2, 2), Color8(STYLE.layer_index(&"riverbed"), 0, 128))


func test_road_without_a_region_gets_the_fallback_ground() -> void:
	var image := TerrainTiles.image(_drawn(["=="]), _rules, STYLE)
	assert_eq(image.get_pixel(0, 0), Color8(STYLE.layer_index(STYLE.fallback.ground), 255, 0))


func test_chunks_cover_the_map_and_its_margin() -> void:
	var rows: Array[String] = []
	for y in 40:
		rows.append(".".repeat(70))
	var parts := _shown(_view(_drawn(rows)))
	assert_eq(parts.size(), 3 * 2, "78 x 48 tiles in chunks of 32")
	assert_eq(_covered(parts), Rect2(-MARGIN, -MARGIN, 78, 48))


func test_only_mountains_cast_shadows() -> void:
	var view := _view(_drawn(["......", ".^^...", "......"]))
	for part: MeshInstance3D in _shown(view):
		assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(_shadows(view), 1, "a mesh of its own, not drawn")
	assert_eq(_shadows(_view(_drawn(["...", "..."]))), 0)


func test_strategic_look_is_one_flat_plane() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	view.set_strategic(true)
	var parts := _shown(view)
	assert_eq(parts.size(), 1)
	assert_eq((parts[0] as MeshInstance3D).get_aabb().size.y, 0.0)
	assert_eq(_covered(parts), Rect2(0, 0, 24, 16).grow(MARGIN))
	view.set_strategic(false)
	assert_gt((_shown(view)[0] as MeshInstance3D).get_aabb().size.y, 0.4)


func test_rebuild_replaces_the_old_terrain() -> void:
	var view := _view(AdventureMapBuilder.doc_example(_rules))
	view.set_strategic(true)
	var map := AdventureMapBuilder.crossing_example(_rules)
	view.build(map, _rules, STYLE, TerrainRelief.of(map, STYLE))
	assert_eq(_shown(view).size(), 1, "still strategic")
	assert_eq(_covered(_shown(view)), Rect2(0, 0, 20, 9).grow(MARGIN))


func test_atlas_import_settings() -> void:
	var settings := ConfigFile.new()
	assert_eq(settings.load(ATLAS + ".import"), OK)
	assert_eq(settings.get_value("remap", "importer"), "2d_array_texture")
	assert_eq(settings.get_value("params", "compress/mode"), 2, "compressed in video memory")
	assert_eq(settings.get_value("params", "mipmaps/generate"), true)
	var texture: TextureLayered = load(ATLAS)
	assert_eq([texture.get_layers(), texture.get_width(), texture.get_height()], [12, 512, 512])
	assert_lte(STYLE.layers.size(), texture.get_layers())
