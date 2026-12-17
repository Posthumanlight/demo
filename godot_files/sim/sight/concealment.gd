class_name Concealment
extends RefCounted
## Concealment (docs/design/attacks-and-damage.md §3.3): a footprint whose every cell is on concealing terrain
## (forest) can't see out and can't be seen. A footprint only partly on such cells is not concealed.


static func is_concealed(grid: BattleGrid, anchor: Vector2i, size: int) -> bool:
	for cell in Footprint.cells(anchor, size):
		if not grid.conceals(cell):
			return false
	return true
