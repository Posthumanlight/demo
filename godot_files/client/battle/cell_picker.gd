class_name CellPicker
extends RefCounted
## Screen position -> grid cell, by intersecting the camera ray with the ground plane.
## Pure math, no physics: every selectable or landable cell is at ground level.

const NO_CELL := Vector2i(-1, -1)


static func pick(camera: Camera3D, screen_pos: Vector2, grid: BattleGrid) -> Vector2i:
	var hit: Variant = GroundPlane.intersect(camera.project_ray_origin(screen_pos),
			camera.project_ray_normal(screen_pos))
	if hit == null:
		return NO_CELL
	var cell := BoardCoords.world_to_cell(hit)
	return cell if grid.in_bounds(cell) else NO_CELL
