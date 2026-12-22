class_name GroundView
extends Node3D
## The battle's ground: one lit plane at y = 0 over the board plus the apron around it, drawn by ground.gdshader
## (contract in docs/design/combat-ui.md §1.3). Inside the board each cell takes its terrain colour from a per-cell
## picture; outside, the apron terrain's colour, so the board and the apron are one seamless surface.

const SHADER := preload("res://client/battle/ground/ground.gdshader")

## The board size (cells) the ground was built for.
var board_cells := Vector2i.ZERO


func build(grid: BattleGrid, palette: TerrainPalette, style: GroundStyle) -> void:
	build_image(TerrainMap.build_image(grid, palette), palette.color_for(style.apron_terrain), style.apron_cells)


## The ground of any map: one pixel per cell, and `apron_cells` of `apron` colour around it.
func build_image(image: Image, apron: Color, apron_cells: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	board_cells = image.get_size()
	var rect := BoardCoords.cells_rect(board_cells).grow(apron_cells * BoardCoords.CELL_SIZE)

	var mesh := PlaneMesh.new()
	mesh.size = rect.size
	mesh.center_offset = Vector3(rect.get_center().x, 0.0, rect.get_center().y)

	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("terrain_map", ImageTexture.create_from_image(image))
	material.set_shader_parameter("board_cells", board_cells)
	material.set_shader_parameter("cell_size", BoardCoords.CELL_SIZE)
	material.set_shader_parameter("apron_color", apron)

	var plane := MeshInstance3D.new()
	plane.name = "Plane"
	plane.mesh = mesh
	plane.material_override = material
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
