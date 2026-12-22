class_name TerritoryFlood
extends RefCounted
## Finds the part of each territory that is connected to its seed by 8-directional steps inside that territory.


## `owner`: territory index per tile (row-major), AdventureMapDef.NO_TERRITORY = not walkable. `seeds`: tile indices,
## any number per territory. Returns 1 for every tile reached, else 0.
static func run(size: Vector2i, owner: PackedByteArray, seeds: PackedInt32Array) -> PackedByteArray:
	var reached := PackedByteArray()
	reached.resize(owner.size())
	var queue := PackedInt32Array()
	for tile in seeds:
		if owner[tile] != AdventureMapDef.NO_TERRITORY and reached[tile] == 0:
			reached[tile] = 1
			queue.append(tile)
	var head := 0
	while head < queue.size():
		var tile := queue[head]
		head += 1
		var own := owner[tile]
		var x := tile % size.x
		var y := tile / size.x
		for ny in range(maxi(y - 1, 0), mini(y + 2, size.y)):
			for nx in range(maxi(x - 1, 0), mini(x + 2, size.x)):
				var next := ny * size.x + nx
				if owner[next] == own and reached[next] == 0:
					reached[next] = 1
					queue.append(next)
	return reached
