class_name TerrainTiles
extends RefCounted
## The picture of an adventure map that world_ground.gdshader reads: one pixel per tile.

## Blue counts water depth in this many steps per tile.
const DEPTH_STEPS := 64


## Red = ground layer, green = 255 on roads, blue = depth of the water in tiles x DEPTH_STEPS (0 on land). A road lies on
## the land its region is mostly made of.
static func image(map: AdventureMapDef, rules: AdventureRules, style: WorldStyle) -> Image:
	var layers := PackedByteArray()
	var shapes: Array[TerrainLook.Shape] = []
	for id in map.terrain_ids:
		var look := style.look_for(id)
		layers.append(_layer(style, look.ground))
		shapes.append(look.shape)
	var under_road := PackedByteArray()
	for territory in map.territories:
		var theme := rules.theme(map.regions[territory.region].theme)
		under_road.append(_layer(style, style.look_for(theme.base if theme != null else &"").ground))
	var tiles := map.terrain.size()
	var water := PackedByteArray()
	water.resize(tiles)
	for tile in tiles:
		water[tile] = int(shapes[map.terrain[tile]] == TerrainLook.Shape.WATER)
	var depth := TileDepth.inside(map.size, water)
	var bytes := PackedByteArray()
	bytes.resize(tiles * 3)
	for tile in tiles:
		var terrain := map.terrain[tile]
		bytes[tile * 3] = layers[terrain]
		if shapes[terrain] == TerrainLook.Shape.ROAD:
			var owner := map.territory[tile] if tile < map.territory.size() else AdventureMapDef.NO_TERRITORY
			bytes[tile * 3] = under_road[owner] if owner < under_road.size() else _layer(style, style.fallback.ground)
			bytes[tile * 3 + 1] = 255
		bytes[tile * 3 + 2] = mini(roundi(depth[tile] * DEPTH_STEPS), 255)
	return Image.create_from_data(map.size.x, map.size.y, false, Image.FORMAT_RGB8, bytes)


static func _layer(style: WorldStyle, ground: StringName) -> int:
	return maxi(style.layer_index(ground), 0)
