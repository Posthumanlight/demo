extends GutTest
## VfxDef: the phases and timing of one visual effect (docs/design/vfx.md).


func _def(speed := 10.0, min_seconds := 0.1, max_seconds := 0.8) -> VfxDef:
	var def := VfxDef.new()
	def.speed = speed
	def.min_travel_seconds = min_seconds
	def.max_travel_seconds = max_seconds
	return def


func test_travel_seconds_scales_with_distance() -> void:
	assert_almost_eq(_def().travel_seconds(4.0), 0.4, 0.0001)


func test_travel_seconds_clamps() -> void:
	assert_almost_eq(_def().travel_seconds(100.0), 0.8, 0.0001)
	assert_almost_eq(_def().travel_seconds(0.01), 0.1, 0.0001)


func test_zero_distance_uses_min_time() -> void:
	assert_almost_eq(_def().travel_seconds(0.0), 0.1, 0.0001)


func test_no_speed_uses_max_time() -> void:
	assert_almost_eq(_def(0.0).travel_seconds(3.0), 0.8, 0.0001)


func test_null_trajectory_is_straight() -> void:
	assert_true(_def().trajectory_or_default() is StraightTrajectory)


func test_has_travel_only_with_a_travel_piece() -> void:
	var def := _def()
	assert_false(def.has_travel())
	def.travel = PackedScene.new()
	assert_true(def.has_travel())
