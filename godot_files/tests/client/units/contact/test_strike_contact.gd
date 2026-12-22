extends GutTest
## StrikeContact: how far an attacker steps so its weapon touches the target, and where it touches. The attacker
## stands on the origin facing +Z; the target stands `distance` away and faces it.

const HEIGHT := 0.7
const DIAGONAL := sqrt(2.0)


## A dagger line pointing forward, its tip `reach` in front of the attacker and `side` to the side.
func _base(reach: float, side := 0.0) -> Vector3:
	return Vector3(side, HEIGHT, reach - 0.35)


func _tip(reach: float, side := 0.0) -> Vector3:
	return Vector3(side, HEIGHT, reach)


func _body(radius: float, top := 1.3) -> HitVolume:
	return HitVolume.new().add(Vector3.ZERO, Vector3(0.0, top, 0.0), radius)


func _step(reach: float, volume: HitVolume, distance: float, side := 0.0) -> float:
	return StrikeContact.step(_base(reach, side), _tip(reach, side), volume, distance)


## How deep the tip ends up behind the target's front surface.
func _depth(reach: float, radius: float, distance: float) -> float:
	return _step(reach, _body(radius), distance) + reach - (distance - radius)


func test_every_reach_and_target_size_ends_one_bite_deep() -> void:
	for reach: float in [0.4, 0.73, 0.84, 1.1]:
		for radius: float in [0.12, 0.35, 0.7]:
			for distance: float in [1.0, DIAGONAL, 1.5, 1.5 * DIAGONAL]:
				if distance - radius - reach < -StrikeContact.MAX_STEP_BACK:
					continue
				assert_almost_eq(_depth(reach, radius, distance), StrikeContact.BITE, 0.004,
					"reach %s radius %s distance %s" % [reach, radius, distance])


func test_a_weapon_longer_than_the_gap_steps_back() -> void:
	var step := _step(1.15, _body(0.15), 1.0)
	assert_almost_eq(step, 1.0 - 0.15 - 1.15 + StrikeContact.BITE, 0.004)
	assert_lt(step, 0.0)


func test_the_step_back_is_limited() -> void:
	assert_almost_eq(_step(2.5, _body(0.15), 1.0), StrikeContact.BITE - StrikeContact.MAX_STEP_BACK, 0.0001)


## The body turned toward the attacker is mirrored: what is on its left is on the attacker's right.
func test_the_target_faces_the_attacker() -> void:
	var one_sided := HitVolume.new().add(Vector3(0.3, HEIGHT, 0.2), Vector3(0.3, HEIGHT, 0.2), 0.1)
	var point := StrikeContact.point(_base(0.7, -0.3), _tip(0.7, -0.3), one_sided, 1.0, _step(0.7, one_sided, 1.0, -0.3))
	assert_almost_eq(point.distance_to(Vector3(-0.3, HEIGHT, 0.7)), 0.0, 0.004)


func test_the_contact_point_is_on_the_near_surface() -> void:
	var body := _body(0.15)
	var point := StrikeContact.point(_base(0.73), _tip(0.73), body, 1.0, _step(0.73, body, 1.0))
	assert_almost_eq(point.distance_to(Vector3(0.0, HEIGHT, 0.85)), 0.0, 0.004)


## A blade that passes beside or above the body still steps up to its front, so there is always a strike.
func test_a_miss_steps_up_to_the_bodys_front() -> void:
	var body := _body(0.15, 0.4)
	for side: float in [0.0, 0.5]:
		assert_almost_eq(_step(0.73, body, 1.0, side), 1.0 - 0.15 - 0.73 + StrikeContact.BITE, 0.004, "side %s" % side)
	var point := StrikeContact.point(_base(0.73), _tip(0.73), body, 1.0, _step(0.73, body, 1.0))
	assert_between(point.y, 0.4, 0.55 + 0.001, "on top of the body, under the blade")


func test_an_empty_volume_is_a_point_on_the_cell_centre() -> void:
	assert_almost_eq(_step(0.7, HitVolume.new(), 1.0), 0.3 + StrikeContact.BITE, 0.0001)
