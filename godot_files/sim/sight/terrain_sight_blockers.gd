class_name TerrainSightBlockers
extends SightBlockers
## Terrain only: a cell blocks if its terrain's sight is BLOCKS (the high wall). Units are ignored (map metrics,
## the piercing line ability).

var grid: BattleGrid


static func create(p_grid: BattleGrid) -> TerrainSightBlockers:
	var b := new()
	b.grid = p_grid
	return b


func blocks(cell: Vector2i) -> bool:
	return grid.blocks_sight(cell)
