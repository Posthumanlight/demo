class_name SiteFinder
extends RefCounted
## Where an object may stand: its footprint and the ring of tiles around it are free land of one territory, and only the
## ring may touch a road (strategic-map-generation.md §4.3). One can always walk around such an object without leaving the
## territory, so placing it never cuts the territory in two. Make a new finder after territories change.

var _ctx: WorldGenContext
var _tiles: Array[PackedInt32Array] = []


func _init(ctx: WorldGenContext) -> void:
	_ctx = ctx
	_tiles = ctx.tiles_by_territory()


## Every legal anchor in a territory, row-major.
func spots(territory: int, def: MapObjectDef) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for tile in _tiles[territory]:
		if _is_free(territory, tile, def.size) and _is_off_road(tile, def.size):
			out.append(_ctx.cell_at(tile))
	return out


## Footprint and ring. Never reads outside the map: rows are read from the anchor's own tile outward to the first tile
## that isn't free, and the map's edge never is.
func _is_free(territory: int, tile: int, size: Vector2i) -> bool:
	var owner := _ctx.territory_of
	var occupied := _ctx.occupied
	var width := _ctx.size.x
	for y in range(-1, size.y + 1):
		var row := tile + y * width
		for x in range(-1, size.x + 1):
			if owner[row + x] != territory or occupied[row + x] == 1:
				return false
	return true


func _is_off_road(tile: int, size: Vector2i) -> bool:
	for y in size.y:
		for x in size.x:
			if _ctx.road[tile + y * _ctx.size.x + x] == 1:
				return false
	return true
