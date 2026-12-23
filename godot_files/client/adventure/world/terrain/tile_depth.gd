class_name TileDepth
extends RefCounted
## How deep each tile lies inside a shape: a mountain rises and a lake darkens towards its middle.


## Per tile of `mask` (1 = inside, row-major) the distance in tiles to the nearest tile outside, 0 outside. A shape
## without an outside has no depth anywhere.
static func inside(size: Vector2i, mask: PackedByteArray) -> PackedFloat32Array:
	var enter := PackedInt32Array()
	enter.resize(mask.size())
	enter.fill(1)
	var outside := PackedInt32Array()
	for tile in mask.size():
		if mask[tile] == 0:
			outside.append(tile)
	var out := PackedFloat32Array()
	for cost in TileSearch.run(size, enter, outside).cost:
		out.append(maxi(cost, 0) / float(GridMath.ORTHO_COST))
	return out
