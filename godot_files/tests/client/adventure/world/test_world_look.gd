extends GutTest
## WorldLook: when the adventure map turns from the 3D look into the strategic one (world-map-view.md §3).


func test_looks_switch_at_their_distances() -> void:
	var look := WorldLook.new()
	assert_false(look.is_strategic, "starts in 3D")
	for step: Array in [[61.0, false], [62.0, true], [57.0, true], [55.0, false], [18.0, false], [230.0, true]]:
		look.update(step[0])
		assert_eq(look.is_strategic, step[1], "distance %s" % step[0])


func test_update_tells_when_the_look_changed() -> void:
	var look := WorldLook.new()
	assert_false(look.update(30.0))
	assert_true(look.update(100.0))
	assert_false(look.update(120.0))
	assert_true(look.update(20.0))


func test_no_flicker_at_the_threshold() -> void:
	var look := WorldLook.new()
	var changes := 0
	for distance: float in [61.0, 63.0, 60.0, 62.0, 58.0]:
		changes += int(look.update(distance))
	assert_eq(changes, 1)


func test_guards_are_models_only_up_close() -> void:
	var look := WorldLook.new()
	for step: Array in [[26.0, true], [39.9, true], [40.0, false], [38.0, false], [36.9, true], [100.0, false], [18.0, true]]:
		look.update(step[0])
		assert_eq(look.shows_guard_models(), step[1], "distance %s" % step[0])


func test_tint_grows_with_distance() -> void:
	var look := WorldLook.new()
	for step: Array in [[18.0, 0.0], [45.0, 0.0], [53.5, 0.4], [62.0, 0.8], [230.0, 0.8]]:
		look.update(step[0])
		assert_almost_eq(look.region_fill(), step[1] as float, 1e-5, "distance %s" % step[0])
