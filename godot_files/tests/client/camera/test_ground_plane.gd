extends GutTest
## GroundPlane: the single ray-vs-ground (y = 0) intersection of the client.


func test_downward_ray_hits_the_ground() -> void:
	var hit: Variant = GroundPlane.intersect(Vector3(1, 4, 1), Vector3(1, -1, 0).normalized())
	assert_not_null(hit)
	assert_almost_eq((hit as Vector3).distance_to(Vector3(5, 0, 1)), 0.0, 1e-4)


func test_horizontal_ray_misses() -> void:
	assert_null(GroundPlane.intersect(Vector3(0, 4, 0), Vector3(1, 0, 0)))


func test_upward_ray_misses() -> void:
	assert_null(GroundPlane.intersect(Vector3(0, 4, 0), Vector3(0, 1, 0)))
