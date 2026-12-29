class_name WorldScreen
extends Node3D
## A screen with the adventure map on it: the map itself (WorldMapView), the camera with its controls, and taps. Base of the
## map preview and the match screen; their scenes bring the nodes Camera3D and World. No game logic lives here.

## A tap on the map: the tile it means (CellPicker.NO_CELL beside the map) and where on the screen it was.
signal tapped(cell: Vector2i, at: Vector2)

const CAMERA_PROFILE := preload("res://client/camera/profiles/adventure_camera.tres")
## Camera distance of the close view.
const CLOSE_DISTANCE := 35.0
## A place this near to the screen's edge, in shares of its size, counts as off screen: the HUD may lie over it.
const EDGE_SHARE := 0.25

## The map on screen; null before the first one.
var map: AdventureMapDef

var _rules: AdventureRules
var _camera_rig: CameraRig
var _taps := TapDetector.new()
## Kept on screen while it moves; null = nothing.
var _followed: Node3D

@onready var _camera: Camera3D = $Camera3D
@onready var _world: WorldMapView = $World


func _ready() -> void:
	if _rules == null:
		_rules = AdventureRules.load_default()
	_world.unit_visuals = UnitVisualCatalog.load_default()
	_camera_rig = CameraRig.new()
	_camera_rig.name = "CameraRig"
	_camera_rig.profile = CAMERA_PROFILE
	_camera_rig.camera = _camera
	_camera_rig.inputs = CameraInputs.create_default()
	add_child(_camera_rig)
	_camera_rig.gesture_started.connect(_taps.cancel)


func _process(_delta: float) -> void:
	if is_instance_valid(_followed):
		_keep_in_view(_followed.global_position)
	_world.set_view_distance(_camera_rig.current_distance())


func _unhandled_input(event: InputEvent) -> void:
	if _taps.feed(event) and map != null:
		tapped.emit(_world.pick(_camera, _taps.tap_position), _taps.tap_position)


## Puts a valid map on screen, seen as a whole. `places`: what stands on it; null = everything, as before a match.
func show_world(new_map: AdventureMapDef, places: MapPlaces = null) -> void:
	map = new_map
	_world.build(map, _rules, places)
	frame_map()


## The whole map, in the free space beside the controls.
func frame_map() -> void:
	_camera_rig.frame_area(_framed_area())
	_world.set_view_distance(_camera_rig.current_distance())


## Glides out until the whole map is seen, or back in to the place in the middle of the screen.
func show_strategic(on: bool) -> void:
	var middle := _framed_area().get_center()
	if on:
		_camera_rig.glide_to(Vector3(middle.x, 0.0, middle.y), _camera_rig.max_distance())
	else:
		_camera_rig.zoom_to_distance(CLOSE_DISTANCE)


## Glides to a tile if it is off screen or close to the edge, from as far away as now.
func look_at_cell(cell: Vector2i) -> void:
	_keep_in_view(BoardCoords.cell_center(cell))


## Keeps something that moves on screen, until it is told to follow something else or nothing (null).
func follow(what: Node3D) -> void:
	_followed = what


func _keep_in_view(place: Vector3) -> void:
	var screen := get_viewport().get_visible_rect()
	var safe := screen.grow_individual(-screen.size.x * EDGE_SHARE, -screen.size.y * EDGE_SHARE,
			-screen.size.x * EDGE_SHARE, -screen.size.y * EDGE_SHARE)
	if _camera.is_position_behind(place) or not safe.has_point(_camera.unproject_position(place)):
		_camera_rig.glide_to(place, _camera_rig.current_distance())


func _framed_area() -> Rect2:
	return BoardCoords.cells_rect(map.size)
