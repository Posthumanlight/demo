class_name MapGenFixtures
extends RefCounted
## Builds a MapGenContext from ASCII rows, cell by cell (no orbit writes), for measurer and check tests
## (test-only; exclude tests/ from exports).
## Terrain legend: `.` open, `,` rough, `w` low wall, `W` high wall, `~` water. Marks (their terrain is open):
## `1` / `2` a deploy zone cell of slot 0 / 1 (role DEPLOY), `*` a site tile (role OBJECTIVE, a GeneratedSite
## with role "centre" whose reserved cells are the tile's (max_footprint + 2)-square clipped to the map).


static func biome() -> MapGenBiome:
	var b := MapGenBiome.new()
	b.id = &"plains"
	b.open = TerrainDef.create(&"open", true, 1)
	b.rough = TerrainDef.create(&"rough", true, 2)
	b.low_obstacle = TerrainDef.create(&"low_wall", false, 1)
	b.high_obstacle = TerrainDef.create(&"high_wall", false, 1, TerrainDef.Sight.BLOCKS)
	b.water = TerrainDef.create(&"water", false, 1)
	return b


static func context_from_ascii(rows: PackedStringArray, preset: MapGenPreset, max_footprint: int,
		symmetry: MapSymmetry = null) -> MapGenContext:
	var sym: MapSymmetry = symmetry if symmetry != null else PointSymmetry.new()
	var terrain_rows := PackedStringArray()
	for row in rows:
		terrain_rows.append(row.replace("1", ".").replace("2", ".").replace("*", "."))
	var ctx := MapGenContext.new()
	ctx.preset = preset
	ctx.symmetry = sym
	ctx.canvas = MapCanvas.from_ascii(terrain_rows, sym)
	ctx.random = MapGenRandom.new(1, 0)
	var request := MapGenRequest.new()
	request.preset = preset
	request.biome = biome()
	request.alliances = [PackedInt32Array([1]), PackedInt32Array([2])]
	request.max_footprint = max_footprint
	request.deploy_area = [max_footprint * max_footprint, max_footprint * max_footprint]
	ctx.request = request
	var zone0: Array[Vector2i] = []
	var zone1: Array[Vector2i] = []
	var size := ctx.canvas.size
	for y in rows.size():
		for x in rows[y].length():
			var cell := Vector2i(x, y)
			match rows[y][x]:
				"1":
					zone0.append(cell)
					ctx.canvas._roles[y * size.x + x] = CellRole.DEPLOY
				"2":
					zone1.append(cell)
					ctx.canvas._roles[y * size.x + x] = CellRole.DEPLOY
				"*":
					ctx.canvas._roles[y * size.x + x] = CellRole.OBJECTIVE
					ctx.sites.append(_site(cell, max_footprint, size))
	ctx.zones = [zone0, zone1]
	ctx.exits = [[], []]
	return ctx


static func _site(cell: Vector2i, max_footprint: int, size: Vector2i) -> GeneratedSite:
	var site := GeneratedSite.new()
	site.cell = cell
	site.role = &"centre"
	var reach := max_footprint + 2
	var low := cell - Vector2i(reach / 2, reach / 2)
	for y in range(low.y, low.y + reach):
		for x in range(low.x, low.x + reach):
			if x >= 0 and y >= 0 and x < size.x and y < size.y:
				site.reserved.append(Vector2i(x, y))
	return site
