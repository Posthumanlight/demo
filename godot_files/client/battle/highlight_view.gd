class_name HighlightView
extends Node3D
## Highlight layers over the board (docs/design/combat-ui.md §2). Callers only say which cells (or unit footprints)
## belong to a layer; the look of every layer is the HighlightTheme. Everything is one flat quad (OverlaySurface)
## drawn by overlay.gdshader from a per-cell data texture (HighlightGrid), uploaded at most once per frame.
## Every method is a safe no-op before `build`.

const LAYER_DEPLOY := &"deploy"
const LAYER_ABILITY_RANGE := &"ability_range"
const LAYER_REACH := &"reach"
const LAYER_PASS_ONLY := &"pass_only"
const LAYER_ZOC := &"zoc"
const LAYER_ABILITY_AREA := &"ability_area"
const LAYER_PATH := &"path"
const LAYER_ATTACK_TARGET := &"attack_target"
const LAYER_ACTIVE := &"active"
const LAYER_SELECTION := &"selection"
## The chosen enemy (attack preview) or the aimed unit (unit-targeted ability): one footprint.
const LAYER_TARGET := &"target"
## The chosen cells: the move destination, an attack's approach destination, an ability's aimed cell. An area
## layer, so a destination overlapping the mover's own footprint never rewrites its footprint key.
const LAYER_DESTINATION := &"destination"
## Turn-feed tap: a pulsing outline that ends by itself and survives `clear_all`.
const LAYER_PING := &"ping"
const PING_SECONDS := 2.0
const SHADER := preload("res://client/battle/highlights/overlay.gdshader")

@export var theme: HighlightTheme = preload("res://client/battle/highlights/highlight_theme.tres")
## How long a ping lasts (tests shorten it).
var ping_seconds := PING_SECONDS

var _grid: HighlightGrid
var _surface: MeshInstance3D
var _material: ShaderMaterial
var _texture: ImageTexture
## The grid changed since the last upload.
var _dirty := false
## Bumped by `build` and every ping: a ping's timer only ends the ping it started.
var _ping_generation := 0


## Starts over for a (new) board: grid, surface and texture sized to it, every layer empty, no ping.
func build(grid: BattleGrid) -> void:
	_ping_generation += 1
	_grid = HighlightGrid.new(Vector2i(grid.width, grid.height), theme.layers.size())
	if _surface == null:
		_create_surface()
	_surface.mesh = OverlaySurface.build(grid)
	_texture = ImageTexture.create_from_image(_grid.to_image())
	_material.set_shader_parameter(&"cells", _texture)
	_material.set_shader_parameter(&"grid_size", _grid.size())
	_push_theme()
	_dirty = false


func grid_size() -> Vector2i:
	return _grid.size() if _grid != null else Vector2i.ZERO


## Replaces `layer`'s cells (an area: one outline around the whole region).
func show_cells(layer: StringName, cells: Array[Vector2i]) -> void:
	var index := _layer_index(layer)
	if index < 0 or _grid == null:
		return
	_grid.set_cells(index, cells)
	_dirty = true


## Replaces `layer`'s unit footprints (each rect outlined on its own, even when they touch).
func show_footprints(layer: StringName, rects: Array[Rect2i]) -> void:
	var index := _layer_index(layer)
	if index < 0 or _grid == null:
		return
	_grid.set_footprints(index, rects)
	_dirty = true


func clear(layer: StringName) -> void:
	var index := _layer_index(layer)
	if index < 0 or _grid == null:
		return
	_grid.clear(index)
	_dirty = true


## Clears every layer but the ping (controllers refresh constantly; the ping ends by itself).
func clear_all() -> void:
	if _grid == null:
		return
	var ping_index := theme.index_of(LAYER_PING)
	for i in mini(theme.layers.size(), HighlightTheme.MAX_LAYERS):
		if i != ping_index:
			_grid.clear(i)
	_dirty = true


## Pulses an outline around `rect` for `ping_seconds`; a new ping replaces the previous one.
func ping(rect: Rect2i) -> void:
	var index := _layer_index(LAYER_PING)
	if index < 0 or _grid == null:
		return
	_grid.set_footprints(index, [rect] as Array[Rect2i])
	_dirty = true
	_ping_generation += 1
	if is_inside_tree():
		get_tree().create_timer(ping_seconds).timeout.connect(_end_ping.bind(_ping_generation))


func cells_in(layer: StringName) -> Array[Vector2i]:
	var index := _layer_index(layer)
	if index < 0 or _grid == null:
		return [] as Array[Vector2i]
	return _grid.cells_in(index)


## The footprint key stored at `cell` (HighlightGrid.footprint_key of the unit outlined there), 0 if none.
func key_at(cell: Vector2i) -> int:
	return _grid.key_at(cell) if _grid != null else 0


func _process(_delta: float) -> void:
	if _dirty and _texture != null:
		_texture.update(_grid.to_image())
		_dirty = false


func _end_ping(generation: int) -> void:
	if generation != _ping_generation or _grid == null:
		return  # a newer ping or a rebuilt board
	_grid.clear(theme.index_of(LAYER_PING))
	_dirty = true


func _layer_index(layer: StringName) -> int:
	var index := theme.index_of(layer)
	if index < 0:
		push_error("HighlightView: unknown layer '%s'" % layer)
	return index


func _create_surface() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.render_priority = 0  # below BoardView.SEE_THROUGH_PRIORITY: see-through blocks tint the overlay
	_surface = MeshInstance3D.new()
	_surface.name = "Overlay"
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.material_override = _material
	add_child(_surface)


## The theme's per-layer look as fixed-size (MAX_LAYERS) uniform arrays, plus the grid and board edge.
func _push_theme() -> void:
	var fills := PackedColorArray()
	var edges := PackedColorArray()
	var widths := PackedFloat32Array()
	var kinds := PackedInt32Array()
	var patterns := PackedInt32Array()
	var pattern_colors := PackedColorArray()
	var pulses := PackedInt32Array()
	for i in HighlightTheme.MAX_LAYERS:
		var style: HighlightLayerStyle = theme.layers[i] if i < theme.layers.size() else null
		if style == null:
			fills.append(Color(0, 0, 0, 0))
			edges.append(Color(0, 0, 0, 0))
			widths.append(0.0)
			kinds.append(0)
			patterns.append(0)
			pattern_colors.append(Color(0, 0, 0, 0))
			pulses.append(0)
			continue
		fills.append(style.fill)
		edges.append(style.edge)
		widths.append(style.edge_width)
		kinds.append(style.kind)
		patterns.append(style.pattern)
		pattern_colors.append(style.pattern_color)
		pulses.append(1 if style.pulse else 0)
	_material.set_shader_parameter(&"layer_count", mini(theme.layers.size(), HighlightTheme.MAX_LAYERS))
	_material.set_shader_parameter(&"fill", fills)
	_material.set_shader_parameter(&"edge", edges)
	_material.set_shader_parameter(&"edge_width", widths)
	_material.set_shader_parameter(&"kind", kinds)
	_material.set_shader_parameter(&"pattern", patterns)
	_material.set_shader_parameter(&"pattern_color", pattern_colors)
	_material.set_shader_parameter(&"pulse", pulses)
	_material.set_shader_parameter(&"grid_color", theme.grid_color)
	_material.set_shader_parameter(&"grid_width_px", theme.grid_width_px)
	_material.set_shader_parameter(&"grid_fade_px", theme.grid_fade_px)
	_material.set_shader_parameter(&"border_color", theme.border_color)
	_material.set_shader_parameter(&"border_width", theme.border_width)
