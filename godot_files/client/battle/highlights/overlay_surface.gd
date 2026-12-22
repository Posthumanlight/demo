class_name OverlaySurface
extends RefCounted
## The flat quad the highlight overlay is drawn on: covers the board just above the ground. UV is in cell space
## (0..width, 0..height), so a shader reads the cell under a fragment straight from UV.

const LIFT := 0.012


static func build(grid: BattleGrid) -> ArrayMesh:
	return build_size(Vector2i(grid.width, grid.height))


## The same over a map of `size` cells.
static func build_size(size: Vector2i) -> ArrayMesh:
	var rect := BoardCoords.cells_rect(size)
	var x0 := rect.position.x
	var z0 := rect.position.y
	var x1 := rect.end.x
	var z1 := rect.end.y
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(x0, LIFT, z0), Vector3(x1, LIFT, z0), Vector3(x1, LIFT, z1), Vector3(x0, LIFT, z1)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(size.x, 0.0), Vector2(size.x, size.y), Vector2(0.0, size.y)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])  # clockwise seen from above = front face (Godot)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
