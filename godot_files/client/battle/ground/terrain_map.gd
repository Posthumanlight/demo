class_name TerrainMap
extends RefCounted
## The ground's per-cell colour picture: one pixel per board cell, the palette colour of that cell's terrain.


static func build_image(grid: BattleGrid, palette: TerrainPalette) -> Image:
	var image := Image.create(grid.width, grid.height, false, Image.FORMAT_RGBA8)
	for y in grid.height:
		for x in grid.width:
			var color := palette.color_for(grid.terrain_at(Vector2i(x, y)).id)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, 1.0))
	return image
