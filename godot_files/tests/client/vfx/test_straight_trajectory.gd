extends GutTest
## StraightTrajectory: a straight line from source to destination.

const FROM := Vector3(1.0, 0.5, 2.0)
const TO := Vector3(5.0, 0.5, -2.0)


func test_position_at_ends_and_middle() -> void:
	var line := StraightTrajectory.new()
	assert_eq(line.position_at(FROM, TO, 0.0), FROM)
	assert_eq(line.position_at(FROM, TO, 1.0), TO)
	assert_eq(line.position_at(FROM, TO, 0.5), Vector3(3.0, 0.5, 0.0))


func test_facing_points_at_the_destination() -> void:
	var facing := StraightTrajectory.new().facing_at(FROM, TO, 0.3)
	assert_almost_eq(facing.distance_to((TO - FROM).normalized()), 0.0, 0.0001)
