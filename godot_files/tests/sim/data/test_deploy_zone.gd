extends GutTest
## DeployZone footprint containment (docs/design/deployment.md).


## A 2-column, 3-row zone: x 0..1, y 0..2.
func _zone() -> DeployZone:
	var cells: Array[Vector2i] = []
	for y in 3:
		for x in 2:
			cells.append(Vector2i(x, y))
	return DeployZone.create(PackedInt32Array([1]), cells)


func test_contains_footprint_inside() -> void:
	assert_true(_zone().contains_footprint(Vector2i(0, 0), 2))
	assert_true(_zone().contains_footprint(Vector2i(1, 2), 1))


func test_contains_footprint_straddling_edge_is_false() -> void:
	assert_false(_zone().contains_footprint(Vector2i(1, 0), 2), "a 2x2 at the last column leaves the zone")
	assert_false(_zone().contains_footprint(Vector2i(0, 2), 2), "a 2x2 at the last row leaves the zone")
