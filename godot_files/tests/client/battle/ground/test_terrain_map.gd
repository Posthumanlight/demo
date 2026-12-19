extends GutTest


func test_terrain_map_pixel_is_the_terrain_colour() -> void:
	var grid := BattleBuilder.new().map(["..~", "w,."]).build().grid
	var palette := TerrainPalette.new()
	var image := TerrainMap.build_image(grid, palette)
	assert_eq(image.get_format(), Image.FORMAT_RGBA8)
	assert_eq(Vector2i(image.get_width(), image.get_height()), Vector2i(grid.width, grid.height))
	for y in grid.height:
		for x in grid.width:
			var want := palette.color_for(grid.terrain_at(Vector2i(x, y)).id)
			var got := image.get_pixel(x, y)
			assert_almost_eq(got.r, want.r, 0.005, "r at %d,%d" % [x, y])
			assert_almost_eq(got.g, want.g, 0.005)
			assert_almost_eq(got.b, want.b, 0.005)
	assert_ne(image.get_pixel(2, 0), image.get_pixel(0, 0), "water differs from open")
