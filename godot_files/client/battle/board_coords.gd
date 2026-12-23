class_name BoardCoords
extends RefCounted
## The single mapping between grid cells and 3D world space for the battle board.
## Grid x -> world +X, grid y -> world +Z. Units always stand at ground level (y = 0).

const CELL_SIZE := 1.0
## World height of one visual block level (TerrainPalette.heights).
const HEIGHT_STEP := 0.6
const TILE_THICKNESS := 0.1


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL_SIZE, 0.0, (cell.y + 0.5) * CELL_SIZE)


## The top left corner of a cell, on the ground.
static func cell_corner(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)


## Ground-level centre of a size x size footprint anchored at `anchor`.
static func footprint_center(anchor: Vector2i, size: int) -> Vector3:
	return Vector3((anchor.x + size * 0.5) * CELL_SIZE, 0.0, (anchor.y + size * 0.5) * CELL_SIZE)


static func world_to_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


static func board_center(grid: BattleGrid) -> Vector3:
	return Vector3(grid.width * CELL_SIZE * 0.5, 0.0, grid.height * CELL_SIZE * 0.5)


## The board's ground rectangle in world X/Z (x -> X, y -> Z).
static func board_rect(grid: BattleGrid) -> Rect2:
	return cells_rect(Vector2i(grid.width, grid.height))


## The ground rectangle of a map of `size` cells, in world X/Z.
static func cells_rect(size: Vector2i) -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size) * CELL_SIZE)


## The board rectangle grown by `margin_cells` on every side: the ground (board + apron) in world X/Z.
static func ground_rect(grid: BattleGrid, margin_cells: int) -> Rect2:
	return board_rect(grid).grow(margin_cells * CELL_SIZE)


static func obstacle_world_height(levels: int) -> float:
	return levels * HEIGHT_STEP
