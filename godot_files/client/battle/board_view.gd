class_name BoardView
extends Node3D
## Draws the battle board: one MultiMesh per terrain type. Passable terrain is a flat
## tile; other terrain is a block whose height comes from TerrainPalette.height_for (visual only).

const TILE_GAP := 0.04


func build(grid: BattleGrid, palette: TerrainPalette) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var cells_by_terrain: Dictionary[TerrainDef, Array] = {}
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var terrain := grid.terrain_at(cell)
			if not cells_by_terrain.has(terrain):
				cells_by_terrain[terrain] = []
			cells_by_terrain[terrain].append(cell)
	for terrain in cells_by_terrain:
		add_child(_terrain_layer(terrain, cells_by_terrain[terrain], palette.color_for(terrain.id),
				palette.height_for(terrain.id)))


func _terrain_layer(terrain: TerrainDef, cells: Array, color: Color, levels: int) -> MultiMeshInstance3D:
	var top := BoardCoords.obstacle_world_height(levels)
	var box_height := top + BoardCoords.TILE_THICKNESS
	var mesh := BoxMesh.new()
	var side := BoardCoords.CELL_SIZE - TILE_GAP
	mesh.size = Vector3(side, box_height, side)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = cells.size()
	var lift := Vector3(0.0, top - box_height * 0.5, 0.0)  # top face at `top`
	for i in cells.size():
		multimesh.set_instance_transform(i, Transform3D(Basis(), BoardCoords.cell_center(cells[i]) + lift))

	var instance := MultiMeshInstance3D.new()
	instance.name = "Terrain_%s" % terrain.id
	instance.multimesh = multimesh
	if levels == 0:
		# A flat tile is the ground: it receives shadows but has nothing to cast them on.
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
