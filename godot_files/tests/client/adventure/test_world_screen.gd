extends GutTest
## What every screen with the world map on it can do (docs/strategic design/world-map-view.md §2, §5).

const SCENE := preload("res://client/adventure/map_preview.tscn")

var _rules := AdventureRules.load_default()
var _screen: WorldScreen


func before_each() -> void:
	_screen = SCENE.instantiate()
	add_child_autofree(_screen)
	await wait_process_frames(1)


func _rig() -> CameraRig:
	return _screen.get_node("CameraRig") as CameraRig


func _show(state: AdventureState) -> WorldMapView:
	_screen.show_world(state.map, MapPlaces.of_state(state))
	return _screen.get_node("World") as WorldMapView


## The tile picked when the top of something on this tile is tapped, seen from close up: there the ground behind it is another
## tile.
func _picked(cell: Vector2i, height := 0.0) -> Vector2i:
	_rig().glide_to(BoardCoords.cell_center(cell), _rig().min_distance())
	_rig().snap()
	var camera := _screen.get_node("Camera3D") as Camera3D
	# As the screen does in every frame: how close the camera is decides what is seen.
	(_screen.get_node("World") as WorldMapView).set_view_distance(_rig().current_distance())
	return (_screen.get_node("World") as WorldMapView).pick(camera,
			camera.unproject_position(BoardCoords.cell_center(cell) + Vector3.UP * height))


func test_a_removed_object_can_not_be_tapped() -> void:
	var state := MatchFixtures.state(_rules)
	var world := _show(state)
	assert_eq(_picked(Vector2i(13, 1), 1.0), Vector2i(13, 1), "the guard's head")
	world.remove_place(MatchFixtures.GUARD)
	assert_ne(_picked(Vector2i(13, 1), 1.0), Vector2i(13, 1), "what is seen behind where it stood")
	assert_eq((world.get_node("Objects") as MapObjectView).count(MapMarkerTheme.GUARD), 0)


func test_a_moved_hero_is_tapped_where_it_stands() -> void:
	var world := _show(MatchFixtures.state(_rules))
	world.show_heroes([Vector2i(4, 4)])
	assert_eq(_picked(Vector2i(4, 4), 1.2), Vector2i(4, 4))
	world.show_heroes([Vector2i(20, 7)])
	assert_ne(_picked(Vector2i(4, 4), 1.2), Vector2i(4, 4))
	assert_eq(_picked(Vector2i(20, 7), 1.2), Vector2i(20, 7))


func test_looking_at_a_place_moves_only_when_it_is_off_screen() -> void:
	_show(MatchFixtures.state(_rules))
	_rig().glide_to(BoardCoords.cell_center(Vector2i(4, 4)), _rig().min_distance())
	_rig().snap()
	var focus := _rig().target.focus
	_screen.look_at_cell(Vector2i(5, 4))
	assert_eq(_rig().target.focus, focus, "it is on screen")
	_screen.look_at_cell(Vector2i(30, 4))
	assert_almost_eq(_rig().target.focus.x, 30.5, 2.0)
	assert_almost_eq(_rig().target.zoom, _rig().current.zoom, 0.001, "from as far as before")


func test_taps_are_reported_with_their_tile() -> void:
	_show(MatchFixtures.state(_rules))
	watch_signals(_screen)
	var camera := _screen.get_node("Camera3D") as Camera3D
	var at := camera.unproject_position(BoardCoords.cell_center(Vector2i(4, 5)))
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		_screen._unhandled_input(event)
	assert_signal_emitted_with_parameters(_screen, "tapped", [Vector2i(4, 5), at])
