class_name CleanupStep
extends MapGenStep
## Step 6 (procedural-battle-maps.md §5.7): removes what no unit could use. All writes are orbit writes and only
## touch unprotected cells (never DEPLOY, OBJECTIVE, LANE or KEEP_OPEN, except the lane rule below). Order:
##
## 1. Lane specks: a blocking cell with role LANE and no blocking orthogonal neighbour (out of bounds does not
##    count) becomes OPEN.
## 2. Pockets: a flood fill over passable terrain (OPEN, ROUGH) from every DEPLOY cell, 8-neighbourhood; a diagonal
##    step needs both orthogonal neighbours passable (the no-corner-cutting idea; legality proper is the
##    measurer's). Unreached passable cells whose role is unprotected become HIGH_OBSTACLE. A protected cell that
##    is unreached stays: the measurer and the repairs deal with it.
## 3. Slivers: a passable FREE cell with >= 7 of its 8 neighbours blocking (out of bounds counts as blocking),
##    judged on the terrain after step 2 (all slivers found first, then written), becomes HIGH_OBSTACLE.
##
## Blocking = LOW_OBSTACLE, HIGH_OBSTACLE, WATER.


func run(ctx: MapGenContext) -> void:
	_lane_specks(ctx.canvas)
	_pockets(ctx.canvas)
	_slivers(ctx.canvas)


static func _blocking_at(canvas: MapCanvas, cell: Vector2i) -> bool:
	if not canvas.in_bounds(cell):
		return true
	var t := canvas.terrain_at(cell)
	return t == TerrainRole.LOW_OBSTACLE or t == TerrainRole.HIGH_OBSTACLE or t == TerrainRole.WATER


static func _passable_at(canvas: MapCanvas, cell: Vector2i) -> bool:
	return canvas.in_bounds(cell) and not _blocking_at(canvas, cell)


func _lane_specks(canvas: MapCanvas) -> void:
	var opened: Array[Vector2i] = []
	for cell in canvas.representatives():
		if canvas.role_at(cell) != CellRole.LANE or not _blocking_at(canvas, cell):
			continue
		var lonely := true
		for dir in GridMath.DIRECTIONS:
			if GridMath.is_diagonal(dir):
				continue
			var n := cell + dir
			if canvas.in_bounds(n) and _blocking_at(canvas, n):
				lonely = false
				break
		if lonely:
			opened.append(cell)
	for cell in opened:
		canvas.write_terrain(cell, TerrainRole.OPEN)


func _pockets(canvas: MapCanvas) -> void:
	var size := canvas.size
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var stack: Array[Vector2i] = []
	for cell in canvas.cells():
		if canvas.role_at(cell) == CellRole.DEPLOY and _passable_at(canvas, cell):
			seen[cell.y * size.x + cell.x] = 1
			stack.append(cell)
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		for dir in GridMath.DIRECTIONS:
			var n := cell + dir
			if not _passable_at(canvas, n) or seen[n.y * size.x + n.x] == 1:
				continue
			if GridMath.is_diagonal(dir) and not (_passable_at(canvas, Vector2i(cell.x + dir.x, cell.y)) \
					and _passable_at(canvas, Vector2i(cell.x, cell.y + dir.y))):
				continue
			seen[n.y * size.x + n.x] = 1
			stack.append(n)
	var sealed: Array[Vector2i] = []
	for cell in canvas.cells():
		if _passable_at(canvas, cell) and seen[cell.y * size.x + cell.x] == 0 and not canvas.is_protected(cell):
			sealed.append(cell)
	for cell in sealed:
		canvas.write_terrain(cell, TerrainRole.HIGH_OBSTACLE)


func _slivers(canvas: MapCanvas) -> void:
	var filled: Array[Vector2i] = []
	for cell in canvas.cells():
		if canvas.role_at(cell) != CellRole.FREE or not _passable_at(canvas, cell):
			continue
		var blocking := 0
		for dir in GridMath.DIRECTIONS:
			if _blocking_at(canvas, cell + dir):
				blocking += 1
		if blocking >= 7:
			filled.append(cell)
	for cell in filled:
		canvas.write_terrain(cell, TerrainRole.HIGH_OBSTACLE)
