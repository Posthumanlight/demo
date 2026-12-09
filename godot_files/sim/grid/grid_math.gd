class_name GridMath
extends RefCounted
## Single source of truth for grid directions and movement costs
## (docs/design/combat-map.md §2, §6.1).

const ORTHO_COST := 2
const DIAG_COST := 3

## The 8 directions in their fixed processing order: N, NE, E, SE, S, SW, W, NW.
## y grows downward, so N is (0, -1).
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]


static func is_diagonal(dir: Vector2i) -> bool:
	return dir.x != 0 and dir.y != 0


## True if `dir` is one of the 8 single-step offsets.
static func is_step(dir: Vector2i) -> bool:
	return dir != Vector2i.ZERO and absi(dir.x) <= 1 and absi(dir.y) <= 1


static func step_base_cost(dir: Vector2i) -> int:
	return DIAG_COST if is_diagonal(dir) else ORTHO_COST


## Converts a `move` stat in tiles into a budget in cost units.
static func tiles_to_budget(tiles: int) -> int:
	return tiles * ORTHO_COST
