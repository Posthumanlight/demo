extends GutTest
## HighlightView: named layers over a per-cell data texture drawn by the overlay shader (docs/design/combat-ui.md §2).

var view: HighlightView
var grid_16x12: BattleGrid
var grid_21x15: BattleGrid


func before_each() -> void:
	grid_16x12 = _grid(16, 12)
	grid_21x15 = _grid(21, 15)
	view = HighlightView.new()
	add_child_autofree(view)


func _grid(width: int, height: int) -> BattleGrid:
	var rows: Array[String] = []
	for y in height:
		rows.append(".".repeat(width))
	return BattleBuilder.new().map(rows).build().grid


func _surface() -> MeshInstance3D:
	for child in view.get_children():
		if child is MeshInstance3D:
			return child
	return null


func _material() -> ShaderMaterial:
	return _surface().material_override as ShaderMaterial


## GUT counts wait_seconds in physics steps, while SceneTreeTimers tick in the idle step after them; the extra
## process frame lets the frame's timers run before the test looks.
func _wait_past(seconds: float) -> void:
	await wait_seconds(seconds)
	await wait_process_frames(1)


func test_show_cells_lands_in_the_grid() -> void:
	view.build(grid_16x12)
	var cells: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 4)]
	view.show_cells(HighlightView.LAYER_REACH, cells)
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 4)] as Array[Vector2i])
	assert_eq(view.cells_in(HighlightView.LAYER_PATH), [] as Array[Vector2i], "other layers stay empty")


func test_show_cells_replaces_the_layer() -> void:
	view.build(grid_16x12)
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(1, 1)] as Array[Vector2i])
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(5, 5)] as Array[Vector2i])
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [Vector2i(5, 5)] as Array[Vector2i])


func test_show_footprints_lands_in_the_grid() -> void:
	view.build(grid_16x12)
	var rects: Array[Rect2i] = [HighlightGrid.footprint_rect(Vector2i(2, 3), 2), HighlightGrid.footprint_rect(Vector2i(4, 3), 1)]
	view.show_footprints(HighlightView.LAYER_ATTACK_TARGET, rects)
	assert_eq(view.cells_in(HighlightView.LAYER_ATTACK_TARGET),
			[Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4)] as Array[Vector2i])


func test_key_at_reads_the_footprint_key() -> void:
	assert_eq(view.key_at(Vector2i(2, 3)), 0, "no grid yet")
	view.build(grid_16x12)
	view.show_footprints(HighlightView.LAYER_ACTIVE, [HighlightGrid.footprint_rect(Vector2i(2, 3), 2)] as Array[Rect2i])
	assert_eq(view.key_at(Vector2i(3, 4)), HighlightGrid.footprint_key(Vector2i(2, 3)))
	assert_eq(view.key_at(Vector2i(5, 5)), 0)


func test_clear_empties_one_layer() -> void:
	view.build(grid_16x12)
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(1, 1)] as Array[Vector2i])
	view.show_cells(HighlightView.LAYER_ZOC, [Vector2i(2, 2)] as Array[Vector2i])
	view.clear(HighlightView.LAYER_REACH)
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [] as Array[Vector2i])
	assert_eq(view.cells_in(HighlightView.LAYER_ZOC), [Vector2i(2, 2)] as Array[Vector2i])


func test_every_layer_constant_is_a_theme_layer() -> void:
	for id: StringName in [HighlightView.LAYER_DEPLOY, HighlightView.LAYER_ABILITY_RANGE, HighlightView.LAYER_REACH,
			HighlightView.LAYER_PASS_ONLY, HighlightView.LAYER_ZOC, HighlightView.LAYER_ABILITY_AREA,
			HighlightView.LAYER_PATH, HighlightView.LAYER_ATTACK_TARGET, HighlightView.LAYER_ACTIVE,
			HighlightView.LAYER_SELECTION, HighlightView.LAYER_TARGET, HighlightView.LAYER_DESTINATION,
			HighlightView.LAYER_PING]:
		assert_gte(view.theme.index_of(id), 0, String(id))


func test_clear_all_keeps_the_ping() -> void:
	view.build(grid_16x12)
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(1, 1)] as Array[Vector2i])
	view.ping(HighlightGrid.footprint_rect(Vector2i(3, 3), 1))
	view.clear_all()
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [] as Array[Vector2i])
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [Vector2i(3, 3)] as Array[Vector2i])


func test_ping_expires() -> void:
	view.ping_seconds = 0.05
	view.build(grid_16x12)
	view.ping(HighlightGrid.footprint_rect(Vector2i(3, 3), 2))
	assert_eq(view.cells_in(HighlightView.LAYER_PING).size(), 4)
	await _wait_past(0.1)
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [] as Array[Vector2i])


func test_a_new_ping_restarts_the_timer() -> void:
	view.ping_seconds = 0.4
	view.build(grid_16x12)
	view.ping(HighlightGrid.footprint_rect(Vector2i(1, 1), 1))
	await _wait_past(0.25)
	view.ping(HighlightGrid.footprint_rect(Vector2i(5, 5), 1))
	await _wait_past(0.25)  # past the first ping's end, not the second's
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [Vector2i(5, 5)] as Array[Vector2i])
	await _wait_past(0.3)
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [] as Array[Vector2i])


func test_rebuild_resizes_and_drops_the_ping() -> void:
	view.build(grid_16x12)
	view.ping(HighlightGrid.footprint_rect(Vector2i(1, 1), 1))
	view.build(grid_21x15)
	assert_eq(view.grid_size(), Vector2i(21, 15))
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [] as Array[Vector2i])
	await _wait_past(view.ping_seconds + 0.05)  # the old timer must not touch the new grid
	assert_eq(view.cells_in(HighlightView.LAYER_PING), [] as Array[Vector2i])


func test_rebuild_resizes_the_surface_and_the_texture() -> void:
	view.build(grid_16x12)
	view.build(grid_21x15)
	assert_eq(_surface().mesh.get_aabb().size.x, 21.0)
	assert_eq(_surface().mesh.get_aabb().size.z, 15.0)
	var texture := _material().get_shader_parameter(&"cells") as Texture2D
	assert_eq(Vector2i(texture.get_width(), texture.get_height()), Vector2i(21, 15))
	assert_eq(_material().get_shader_parameter(&"grid_size"), Vector2i(21, 15))


## Headless, the dummy renderer drops the pixels of ImageTexture.update, so this counts uploads (`changed`);
## the encoding itself is HighlightGrid.to_image's (test_highlight_grid.gd).
func test_writes_are_uploaded_once_per_frame() -> void:
	view.build(grid_16x12)
	var texture := _material().get_shader_parameter(&"cells") as ImageTexture
	var uploads := [0]
	texture.changed.connect(func() -> void: uploads[0] += 1)
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(2, 1)] as Array[Vector2i])
	view.show_footprints(HighlightView.LAYER_ACTIVE, [HighlightGrid.footprint_rect(Vector2i(4, 4), 1)] as Array[Rect2i])
	view.clear(HighlightView.LAYER_PATH)
	assert_eq(uploads[0], 0, "writes only mark the texture dirty")
	await wait_process_frames(2)
	assert_eq(uploads[0], 1, "one upload for the frame's writes, none without writes")
	assert_eq(_material().get_shader_parameter(&"cells"), texture, "updated in place")


func test_theme_is_pushed_padded_to_sixteen() -> void:
	view.build(grid_16x12)
	var material := _material()
	assert_eq(material.get_shader_parameter(&"layer_count"), view.theme.layers.size())
	for uniform: StringName in [&"fill", &"edge", &"edge_width", &"kind", &"pattern", &"pattern_color", &"pulse"]:
		var values: Variant = material.get_shader_parameter(uniform)
		assert_eq(values.size(), HighlightTheme.MAX_LAYERS, String(uniform))
	var active := view.theme.index_of(HighlightView.LAYER_ACTIVE)
	assert_eq((material.get_shader_parameter(&"edge") as PackedColorArray)[active], view.theme.layers[active].edge)
	assert_eq((material.get_shader_parameter(&"kind") as PackedInt32Array)[active], HighlightLayerStyle.Kind.FOOTPRINT)


func test_surface_is_one_unshadowed_quad_below_the_see_through_blocks() -> void:
	view.build(grid_16x12)
	view.build(grid_16x12)
	var surfaces := view.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
	assert_eq(surfaces.size(), 1, "rebuilt in place")
	assert_eq(_surface().cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(_material().render_priority, RenderOrder.OVERLAY)
	assert_lt(_material().render_priority, RenderOrder.SEE_THROUGH, "see-through blocks always tint the overlay")
	assert_lt(_material().render_priority, 0, "before every default-priority transparent thing (VFX)")


func test_everything_is_a_no_op_before_build() -> void:
	view.show_cells(HighlightView.LAYER_REACH, [Vector2i(1, 1)] as Array[Vector2i])
	view.show_footprints(HighlightView.LAYER_ACTIVE, [Rect2i(1, 1, 1, 1)] as Array[Rect2i])
	view.ping(Rect2i(1, 1, 1, 1))
	view.clear(HighlightView.LAYER_REACH)
	view.clear_all()
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [] as Array[Vector2i])
	assert_eq(view.grid_size(), Vector2i.ZERO)
	await wait_process_frames(1)
	assert_push_error_count(0)


func test_an_unknown_layer_is_a_programming_error() -> void:
	view.build(grid_16x12)
	view.show_cells(&"no_such_layer", [Vector2i(1, 1)] as Array[Vector2i])
	assert_push_error("no_such_layer")
	assert_eq(view.cells_in(HighlightView.LAYER_REACH), [] as Array[Vector2i])
