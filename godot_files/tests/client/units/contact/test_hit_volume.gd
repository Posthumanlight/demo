extends GutTest
## HitVolume: a body as capsules, and how far a weapon's line is from it (docs/art/unit-models.md).


## An upright post on the origin: radius 0.2, ground to 1 m.
func _post() -> HitVolume:
	return HitVolume.new().add(Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.2)


func test_gap_is_the_distance_to_the_surface() -> void:
	assert_almost_eq(_post().gap(Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, 1.0)), 0.8, 0.0001)


func test_gap_is_negative_inside() -> void:
	assert_almost_eq(_post().gap(Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, 0.15)), -0.05, 0.0001)


func test_gap_takes_the_nearest_capsule() -> void:
	var volume := _post().add(Vector3(0.0, 0.5, 0.6), Vector3(0.0, 0.5, 0.6), 0.1)
	assert_almost_eq(volume.gap(Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, 1.0)), 0.3, 0.0001)


## A blade crossing in front touches with its middle, not its tip.
func test_the_whole_weapon_counts_not_only_its_tip() -> void:
	assert_almost_eq(_post().gap(Vector3(-1.0, 0.5, 0.5), Vector3(1.0, 0.5, 0.5)), 0.3, 0.0001)


func test_touch_point_lies_on_the_surface_facing_the_weapon() -> void:
	var point := _post().touch_point(Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, 1.0))
	assert_almost_eq(point.distance_to(Vector3(0.0, 0.5, 0.2)), 0.0, 0.0001)


## A weapon line that crosses the capsule's axis has no nearest direction: the point is still on its front.
func test_touch_point_of_a_line_through_the_axis_is_on_the_front() -> void:
	var point := _post().touch_point(Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, -0.5))
	assert_almost_eq(point.distance_to(Vector3(0.0, 0.5, 0.2)), 0.0, 0.0001)


func test_front_at_a_height() -> void:
	var volume := HitVolume.new() \
		.add(Vector3(-0.1, 0.2, 0.0), Vector3(0.1, 0.2, 0.0), 0.3) \
		.add(Vector3(-0.1, 1.0, 0.1), Vector3(0.1, 1.0, 0.1), 0.1)
	assert_almost_eq(volume.front_at(0.2), 0.3, 0.0001)
	assert_almost_eq(volume.front_at(1.0), 0.2, 0.0001)


func test_front_of_an_upright_capsule_is_its_radius_at_any_height_on_it() -> void:
	for height: float in [0.0, 0.33, 0.7, 1.0]:
		assert_almost_eq(_post().front_at(height), 0.2, 0.0001, str(height))


func test_front_above_the_body_is_the_nearest_capsules() -> void:
	assert_almost_eq(_post().front_at(5.0), 0.2, 0.0001)


func test_an_empty_volume() -> void:
	var volume := HitVolume.new()
	assert_true(volume.is_empty())
	assert_eq(volume.front_at(0.5), 0.0)
	assert_false(_post().is_empty())
