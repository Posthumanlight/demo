extends GutTest
## CameraBounds: where a rig's focus may go.


func test_base_bounds_are_unbounded() -> void:
	assert_eq(CameraBounds.new().clamp_focus(Vector3(-50, 0, 99)), Vector3(-50, 0, 99))


func test_rect_bounds_clamp_x_and_z() -> void:
	var bounds := RectCameraBounds.new(Rect2(0, 0, 12, 8))
	assert_eq(bounds.clamp_focus(Vector3(-5, 0, 3)), Vector3(0, 0, 3))
	assert_eq(bounds.clamp_focus(Vector3(20, 0, 20)), Vector3(12, 0, 8))


func test_rect_bounds_keep_inside_points() -> void:
	var bounds := RectCameraBounds.new(Rect2(0, 0, 12, 8))
	assert_eq(bounds.clamp_focus(Vector3(3.5, 0, 7)), Vector3(3.5, 0, 7))


func test_rect_bounds_put_focus_on_the_ground() -> void:
	assert_eq(RectCameraBounds.new(Rect2(0, 0, 12, 8)).clamp_focus(Vector3(1, 3, 1)), Vector3(1, 0, 1))
