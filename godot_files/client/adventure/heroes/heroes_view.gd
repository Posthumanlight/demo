class_name HeroesView
extends Node3D
## The heroes of a match on the world map: a figure with a ring in its player's colour, walking when the events say so, and a
## flat token instead in the strategic look (docs/strategic design/world-map-view.md §1, §3).

## A hero is about to walk; the camera may want to follow.
signal walking(hero_id: int, from: Vector2i, to: Vector2i)
## It has arrived.
signal walked(hero_id: int)

## A whole day's walk takes about three seconds.
const STEP_SECONDS := 0.1
const SELECTION_COLOR := Color(1.0, 0.95, 0.6, 0.55)
const SELECTION_RADIUS := 0.62
## Above the grid overlay, below the ring.
const SELECTION_LIFT := 0.015
## Width of a token in shares of the map's longer side, like a control node's (MapGraphView).
const TOKEN_WIDTH := 0.034
const TOKEN_RIM := 0.22

## Seconds per step (tests shorten it).
var step_seconds := STEP_SECONDS

var _views: Dictionary[int, UnitView] = {}
var _cells: Dictionary[int, Vector2i] = {}
var _selection := _make_selection()
var _selected := 0
var _strategic := false
## The walk being shown, or the last one.
var _walk_now := PathWalk.new()


## Everybody where the state has them; nobody is selected.
func build(state: AdventureState, palette: SidePalette, visuals: HeroVisualCatalog) -> void:
	select(0)
	NodeChildren.clear(self)
	_views.clear()
	_cells.clear()
	var token_width := TOKEN_WIDTH * maxi(state.map.size.x, state.map.size.y)
	for hero in state.sorted_heroes():
		var visual := visuals.visual_for(hero.def.id)
		var color := palette.color_for(hero.player)
		var view := UnitView.create(FigureFactory.figure(visual.figure if visual != null else null, 1, color), 1, color)
		view.name = "Hero_%d" % hero.id
		view.set_label(hero.def.display_name)
		view.add_child(_make_token(hero.def.display_name, color, token_width))
		put(hero.id, view, hero.cell)
	set_strategic(_strategic)


## Puts a hero's view on a tile, in place of the one it had.
func put(hero_id: int, view: UnitView, cell: Vector2i) -> void:
	_views[hero_id] = view
	_cells[hero_id] = cell
	view.position = BoardCoords.cell_center(cell)
	add_child(view)


## Null for an unknown hero.
func view(hero_id: int) -> UnitView:
	return _views.get(hero_id)


## Where the heroes stand on screen, by hero id.
func cells() -> Array[Vector2i]:
	return _cells.values()


## Marks a hero; 0 = none.
func select(hero_id: int) -> void:
	_selected = hero_id if _views.has(hero_id) else 0
	if _selection.get_parent() != null:
		_selection.get_parent().remove_child(_selection)
	if _selected != 0:
		_views[_selected].add_child(_selection)


func selected() -> int:
	return _selected


## The strategic look shows tokens instead of figures.
func set_strategic(on: bool) -> void:
	_strategic = on
	for id in _views:
		for part: Node3D in _views[id].get_children():
			if part != _selection:
				part.visible = (part.name == &"Token") == on
	_selection.visible = not on


## Brings a walk that is being shown to its end at once.
func hurry() -> void:
	_walk_now.hurry()


func register_animations(player: EventPlayer) -> void:
	player.register(HeroMovedEvent.TYPE, _walk)


func _walk(event: HeroMovedEvent) -> void:
	var walker := view(event.hero_id)
	if walker == null:
		return
	walking.emit(event.hero_id, event.from, event.path[-1])
	_cells[event.hero_id] = event.path[-1]
	_walk_now = PathWalk.new()
	await _walk_now.run(walker, event.from, event.path, BoardCoords.cell_center, step_seconds)
	walked.emit(event.hero_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_selection) and _selection.get_parent() == null:
		_selection.free()


static func _make_selection() -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = SELECTION_RADIUS
	disc.bottom_radius = SELECTION_RADIUS
	disc.height = 0.005
	disc.radial_segments = 32
	disc.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = SELECTION_COLOR
	disc.material = material
	var out := MeshInstance3D.new()
	out.name = "Selection"
	out.mesh = disc
	out.position.y = SELECTION_LIFT
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## A light-rimmed disc with the hero's initial, `width` tiles wide. It is drawn over everything else: a hero in front of its
## city stands where the region's name is written.
static func _make_token(hero_name: String, color: Color, width: float) -> Node3D:
	var style := MapMarkerStyle.new()
	style.color = color
	style.letter = hero_name.left(1)
	var token := Node3D.new()
	token.name = "Token"
	# Without a depth test the later triangles lie on top: first the rim, then the disc.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[1.0 + TOKEN_RIM, Color.WHITE], [1.0, color]]:
		tool.append_from(MapTokenMeshes.prism(MapMarkerStyle.Shape.DISC,
				Vector3(part[0], MapTokenMeshes.HEIGHT, part[0]), part[1]), 0, Transform3D())
	var painted := StandardMaterial3D.new()
	painted.vertex_color_use_as_albedo = true
	painted.vertex_color_is_srgb = true
	tool.set_material(painted)
	var meshes: Array[Mesh] = [tool.commit(), MapTokenMeshes.top(style)]
	token.scale = Vector3(width, 1.0, width)
	for i in meshes.size():
		var part := MeshInstance3D.new()
		part.mesh = meshes[i]
		part.position.y = MapTokenMeshes.HEIGHT if i == meshes.size() - 1 else 0.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		token.add_child(part)
		var material := meshes[i].surface_get_material(0) as StandardMaterial3D
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		material.render_priority = RenderOrder.TOKEN + i
	return token
