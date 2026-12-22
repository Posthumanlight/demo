class_name TileField
extends RefCounted
## What a TileSearch found: per tile (row-major) its cheapest cost, which source it was reached from and the tile
## before it on the way.

const UNREACHED := -1

var size := Vector2i.ZERO
## Cheapest cost from any source; UNREACHED if there is no way.
var cost := PackedInt32Array()
## Index into the search's `sources` list, or UNREACHED.
var source := PackedInt32Array()
## Tile index before this one; UNREACHED for sources and unreached tiles.
var parent := PackedInt32Array()


func _init(p_size: Vector2i) -> void:
	size = p_size
	for layer: PackedInt32Array in [cost, source, parent]:
		layer.resize(size.x * size.y)
		layer.fill(UNREACHED)


func cost_at(cell: Vector2i) -> int:
	return cost[cell.y * size.x + cell.x]


func reached(cell: Vector2i) -> bool:
	return cost_at(cell) != UNREACHED


## The cheapest path from its source to `cell`, both included; empty if unreached.
func path_to(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not reached(cell):
		return out
	var tile := cell.y * size.x + cell.x
	while tile != UNREACHED:
		out.append(Vector2i(tile % size.x, tile / size.x))
		tile = parent[tile]
	out.reverse()
	return out
