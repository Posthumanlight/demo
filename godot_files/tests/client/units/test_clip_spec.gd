extends GutTest
## ClipSpec: how long a (section of a) clip plays at its speed.


func _spec(from := 0.0, to := -1.0, speed := 1.0) -> ClipSpec:
	var spec := ClipSpec.new()
	spec.clip = &"Any"
	spec.from_seconds = from
	spec.to_seconds = to
	spec.speed = speed
	return spec


func test_defaults_play_the_whole_clip() -> void:
	assert_almost_eq(_spec().played_seconds(9.33), 9.33, 0.0001)


func test_a_section_at_speed() -> void:
	assert_almost_eq(_spec(2.0, 8.0, 4.0).played_seconds(9.33), 1.5, 0.0001)


func test_to_minus_one_means_clip_end() -> void:
	assert_almost_eq(_spec(0.0, -1.0, 2.0).played_seconds(3.73), 1.865, 0.0001)
	assert_almost_eq(_spec(0.0, -1.0, 2.0).end_seconds(3.73), 3.73, 0.0001)


func test_section_end_is_clamped_to_the_clip() -> void:
	assert_almost_eq(_spec(1.0, 50.0).end_seconds(4.0), 4.0, 0.0001)
	assert_almost_eq(_spec(1.0, 50.0).played_seconds(4.0), 3.0, 0.0001)
