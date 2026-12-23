extends GutTest
## CameraRig: target/current poses, anchored zoom, pans, bounds, smoothing and input dispatch.

const AREA := Rect2(0, 0, 12, 8)
const EPS := 0.01

var rig: CameraRig


## Records the events it was offered; consumes them when `consume` is set.
class StubInput extends CameraInput:
	var consume := false
	var seen := 0

	func handle(_event: InputEvent, _rig: CameraRig) -> bool:
		seen += 1
		return consume


func before_each() -> void:
	rig = CameraRig.new()
	var profile := CameraProfile.new()
	profile.smoothing = 0.0
	rig.profile = profile
	add_child_autofree(rig)
	rig.frame_area(AREA)


## The ground point the real camera shows under `screen`.
func _seen_ground(screen: Vector2) -> Vector3:
	return GroundPlane.intersect(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))


func _centre() -> Vector2:
	return rig.viewport_size() * 0.5


func test_frame_area_starts_fully_out_at_centre() -> void:
	assert_eq(rig.target.focus, Vector3(6, 0, 4))
	assert_eq(rig.target.zoom, 1.0)
	assert_eq(rig.current.focus, Vector3(6, 0, 4))
	var expected := CameraMath.transform_for(rig.target, rig.profile, rig.max_distance())
	assert_almost_eq(rig.camera.global_transform.origin.distance_to(expected.origin), 0.0, 1e-4)
	assert_eq(rig.camera.fov, rig.profile.fov_degrees)


func test_max_distance_fits_the_area() -> void:
	assert_almost_eq(rig.max_distance(), CameraMath.fit_distance(AREA.size, 45.0, 1.15), 1e-4)
	assert_eq(rig.min_distance(), rig.profile.min_distance)


func test_zoom_in_keeps_point_under_cursor() -> void:
	var p := rig.viewport_size() * Vector2(0.3, 0.6)
	var before := _seen_ground(p)
	rig.zoom_at(-0.3, p)
	rig.snap()
	assert_almost_eq(rig.target.zoom, 0.7, 1e-5)
	assert_almost_eq(_seen_ground(p).distance_to(before), 0.0, EPS)


func test_zoom_is_clamped() -> void:
	rig.zoom_at(-5.0, _centre())
	assert_eq(rig.target.zoom, 0.0)
	rig.zoom_at(5.0, _centre())
	assert_eq(rig.target.zoom, 1.0)


func test_zoom_at_corner_stays_in_bounds() -> void:
	var allowed := AREA.grow(rig.profile.bounds_margin)
	for corner: Vector2 in [Vector2.ZERO, rig.viewport_size()]:
		for i in 20:
			rig.zoom_at(-0.08, corner)
			var f := rig.target.focus
			assert_false(is_nan(f.x) or is_nan(f.z), "focus is a number")
			assert_between(f.x, allowed.position.x, allowed.end.x, "focus x")
			assert_between(f.z, allowed.position.y, allowed.end.y, "focus z")
		rig.zoom_at(5.0, _centre())


func test_zoom_to_distance_glides_and_is_clamped() -> void:
	rig.profile.smoothing = 12.0
	var focus := rig.target.focus
	var start := rig.current_distance()
	rig.zoom_to_distance(6.0)
	assert_eq(rig.current_distance(), start, "nothing jumps")
	rig.advance(0.05)
	assert_between(rig.current_distance(), 6.0, start)
	rig.advance(10.0)
	assert_almost_eq(rig.current_distance(), 6.0, 1e-3)
	assert_eq(rig.target.focus, focus)
	rig.zoom_to_distance(9999.0)
	assert_eq(rig.target.zoom, 1.0)
	rig.zoom_to_distance(0.0)
	assert_eq(rig.target.zoom, 0.0)


func test_glide_to_a_place() -> void:
	rig.profile.smoothing = 12.0
	rig.glide_to(Vector3(3, 0, 2), 5.0)
	assert_eq(rig.current.focus, Vector3(6, 0, 4), "nothing jumps")
	rig.advance(10.0)
	assert_eq(rig.current.focus, Vector3(3, 0, 2))
	assert_almost_eq(rig.current_distance(), 5.0, 1e-3)
	rig.glide_to(Vector3(500, 0, 2), 5.0)
	assert_eq(rig.target.focus.x, AREA.end.x + rig.profile.bounds_margin, "inside the bounds")


func test_zoom_to_distance_does_nothing_on_a_tiny_board() -> void:
	rig.frame_area(Rect2(0, 0, 1, 1))
	rig.zoom_to_distance(1.0)
	assert_eq(rig.target.zoom, 1.0)


func test_tiny_board_zoom_is_noop() -> void:
	rig.frame_area(Rect2(0, 0, 1, 1))
	var before := rig.camera.global_transform
	assert_almost_eq(rig.current_distance(), rig.profile.min_distance, 1e-5)
	rig.zoom_at(-0.5, rig.viewport_size() * Vector2(0.2, 0.3))
	rig.snap()
	assert_eq(rig.target.zoom, 1.0, "no zoom, so no tilt either")
	assert_true(rig.camera.global_transform.is_equal_approx(before), "the camera does not move")


func test_pan_screen_drags_ground() -> void:
	rig.zoom_at(-0.5, _centre())
	rig.snap()
	var a := _centre()
	var b := a + Vector2(60, -40)
	var grabbed := _seen_ground(a)
	rig.pan_screen(a, b)
	rig.snap()
	assert_almost_eq(_seen_ground(b).distance_to(grabbed), 0.0, EPS)


func test_immediate_pan_moves_the_view_at_once() -> void:
	rig.profile.smoothing = 12.0
	rig.zoom_at(-0.5, _centre())
	rig.snap()
	var a := _centre()
	var b := a + Vector2(-80, 50)
	var grabbed := _seen_ground(a)
	rig.pan_screen(a, b, true)
	assert_almost_eq(_seen_ground(b).distance_to(grabbed), 0.0, EPS, "no advance needed")
	assert_true(rig.current.is_near(rig.target, 1e-5))


func test_immediate_pan_keeps_a_zoom_glide() -> void:
	rig.profile.smoothing = 12.0
	rig.zoom_at(-0.3, _centre())
	rig.pan_screen(_centre(), _centre() + Vector2(30, 0), true)
	assert_eq(rig.current.zoom, 1.0, "the zoom still eases")
	assert_almost_eq(rig.target.zoom, 0.7, 1e-5)


func test_pan_view_directions() -> void:
	rig.zoom_at(-0.5, _centre())
	var start := rig.target.focus
	rig.pan_view(Vector2(0, 1))
	assert_lt(rig.target.focus.z, start.z, "up the screen = toward -Z")
	var mid := rig.target.focus
	rig.pan_view(Vector2(1, 0))
	assert_gt(rig.target.focus.x, mid.x, "right on the screen = +X")


func test_pans_are_clamped() -> void:
	rig.pan_view(Vector2(100, 0))
	assert_eq(rig.target.focus.x, AREA.end.x + rig.profile.bounds_margin)


func test_smoothing_converges() -> void:
	rig.profile.smoothing = 12.0
	rig.zoom_at(-0.5, _centre())
	rig.advance(0.016)
	assert_lt(rig.current.zoom, 1.0)
	assert_gt(rig.current.zoom, rig.target.zoom)
	rig.advance(5.0)
	assert_true(rig.current.is_near(rig.target, 1e-6))


func test_zero_delta_does_not_move() -> void:
	rig.profile.smoothing = 12.0
	rig.zoom_at(-0.5, _centre())
	rig.advance(0.0)
	assert_eq(rig.current.zoom, 1.0)


func test_input_dispatch_stops_at_the_first_consumer() -> void:
	var first := StubInput.new()
	first.consume = true
	var second := StubInput.new()
	rig.inputs = [first, second]
	rig._unhandled_input(InputEventMouseMotion.new())
	assert_eq(first.seen, 1)
	assert_eq(second.seen, 0)


func test_input_dispatch_passes_unconsumed_events_on() -> void:
	var first := StubInput.new()
	var second := StubInput.new()
	rig.inputs = [first, second]
	rig._unhandled_input(InputEventMouseMotion.new())
	assert_eq(second.seen, 1)
