class_name WorldMapView
extends Node3D
## The adventure map on screen (docs/strategic design/world-map-view.md): builds every part from a map and the style data,
## switches between the 3D look and the strategic look by the camera's distance, and tells which tile a tap means. It
## changes nothing in the map and knows nothing about who shows it; the owner moves the camera and passes its distance.

signal look_changed(strategic: bool)

const THEME := preload("res://client/adventure/map_marker_theme.tres")
const STYLE := preload("res://client/adventure/world/world_style.tres")
const LIGHTING := preload("res://client/adventure/world/world_lighting.tscn")
## How far shadows are drawn, in camera distances: everything on screen, and no more, so that they stay sharp up close.
const SHADOW_REACH := 1.6
## Size of the shadow picture while a map is on screen. It looks the same as the project's larger one and saves 2 ms.
const SHADOW_PIXELS := 2048
const SHADOW_SETTING := "rendering/lights_and_shadows/directional_shadow/"

## Thin lines around the tiles an army can stand on.
var show_grid: bool:
	get:
		return _overlay.show_grid
	set(value):
		_overlay.show_grid = value

## Up close guards are shown as the units they are; null = always as flat icons. Set it before `build`.
var unit_visuals: UnitVisualCatalog

var _map: AdventureMapDef
var _places: MapPlaces
var _picker: WorldPicker
var _look := WorldLook.new()
var _distance := 0.0
var _terrain := TerrainView.new()
var _overlay := MapOverlayView.new()
var _objects := MapObjectView.new()
var _guards := GuardsView.new()
var _decor := DecorView.new()
var _graph := MapGraphView.new()
var _sun: DirectionalLight3D


func _init() -> void:
	var lighting := LIGHTING.instantiate()
	_sun = lighting.get_node("Sun")
	add_child(lighting)
	for part: Array in [[_terrain, "Terrain"], [_overlay, "Overlay"], [_objects, "Objects"], [_guards, "Guards"],
			[_decor, "Decor"], [_graph, "Graph"]]:
		(part[0] as Node).name = part[1]
		add_child(part[0])
	_apply_look()


func _enter_tree() -> void:
	_set_shadow_pixels(SHADOW_PIXELS)


func _exit_tree() -> void:
	_set_shadow_pixels(ProjectSettings.get_setting_with_override(SHADOW_SETTING + "size"))


## Shows a valid map in place of the last one, in the 3D look until the camera's distance is known. `places`: what stands on
## it; null = everything, as before a match.
func build(map: AdventureMapDef, rules: AdventureRules, places: MapPlaces = null) -> void:
	set_view_distance(0.0)
	_map = map
	_places = places if places != null else MapPlaces.of_map(map, rules)
	var relief := TerrainRelief.of(map, STYLE)
	var scatter := DecorScatter.new(map, rules, STYLE)
	_picker = WorldPicker.new(map, _places, THEME, relief, scatter)
	_terrain.build(map, rules, STYLE, relief)
	_overlay.build(map, THEME)
	_objects.build(_places, THEME)
	_guards.setup(map, rules, unit_visuals, THEME.style_for(MapMarkerTheme.GUARD).color)
	_place_guards()
	_decor.build(scatter, map.size)
	_graph.build(MapGraphModel.from_map(map, rules), THEME)


## Takes an object or guard off the map.
func remove_place(id: int) -> void:
	var key := _places.remove(id)
	if key != &"":
		_objects.update(key)
		_picker.set_kind(key, _places.areas(key))
	if key == MapMarkerTheme.GUARD:
		_place_guards()


## Everything that stands on the map is new, the land is the same.
func set_places(places: MapPlaces) -> void:
	for key in _places.keys():
		_picker.set_kind(key, [])
	_places = places
	_objects.build(places, THEME)
	for key in places.keys():
		_picker.set_kind(key, places.areas(key))
	_place_guards()


## Heroes that somebody else draws stand on these tiles: they can be tapped there.
func show_heroes(cells: Array[Vector2i]) -> void:
	var areas: Array[Rect2i] = []
	for cell in cells:
		areas.append(Rect2i(cell, Vector2i.ONE))
	_picker.set_kind(MapMarkerTheme.HERO, areas)


func is_strategic() -> bool:
	return _look.is_strategic


## Call whenever the camera's distance from the ground may have changed.
func set_view_distance(distance: float) -> void:
	if distance == _distance:
		return
	_distance = distance
	var changed := _look.update(distance)
	if _picker != null and _shows_guard_models() != _guards.visible:
		_apply_guard_look()
	_overlay.region_fill = _look.region_fill()
	_sun.directional_shadow_max_distance = distance * SHADOW_REACH
	if changed:
		_apply_look()
		look_changed.emit(_look.is_strategic)


## The tile seen at a point of the screen; CellPicker.NO_CELL outside the map.
func pick(camera: Camera3D, screen_pos: Vector2) -> Vector2i:
	if _map == null:
		return CellPicker.NO_CELL
	if _look.is_strategic:
		return CellPicker.pick_in(camera, screen_pos, _map.size)
	return _picker.pick(camera.project_ray_origin(screen_pos), camera.project_ray_normal(screen_pos))


## The renderer has one shadow picture for all suns, so the size is given back when the map leaves the screen.
static func _set_shadow_pixels(size: int) -> void:
	RenderingServer.directional_shadow_atlas_set_size(size,
			ProjectSettings.get_setting_with_override(SHADOW_SETTING + "16_bits"))


func _place_guards() -> void:
	if unit_visuals != null:
		_guards.show_guards(_places.ids(MapMarkerTheme.GUARD))
	_apply_guard_look()


func _shows_guard_models() -> bool:
	return unit_visuals != null and _look.shows_guard_models()


## A guard is either its model, as tall as a hero, or a flat icon, and is tapped as what it looks like. (The strategic look
## hides the icons with all objects.)
func _apply_guard_look() -> void:
	var models := _shows_guard_models()
	_guards.visible = models
	_objects.set_shown(MapMarkerTheme.GUARD, not models)
	_picker.set_kind(MapMarkerTheme.GUARD, _places.areas(MapMarkerTheme.GUARD),
			THEME.style_for(MapMarkerTheme.HERO if models else MapMarkerTheme.GUARD))


func _apply_look() -> void:
	_terrain.set_strategic(_look.is_strategic)
	_objects.visible = not _look.is_strategic
	_decor.visible = not _look.is_strategic
	_graph.visible = _look.is_strategic
