class_name DeployZone
extends Resource
## Where the listed sides may place units at the start of a battle (docs/design/combat-map.md §13).
## A scenario with no zones has no placement rule; with zones, every placement lies inside the zone listing its side.

@export var sides := PackedInt32Array()
@export var cells: Array[Vector2i] = []


static func create(p_sides: PackedInt32Array, p_cells: Array[Vector2i]) -> DeployZone:
	var z := DeployZone.new()
	z.sides = p_sides.duplicate()
	z.cells = p_cells.duplicate()
	return z


func has_side(side: int) -> bool:
	return sides.has(side)
