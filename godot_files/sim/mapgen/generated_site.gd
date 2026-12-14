class_name GeneratedSite
extends RefCounted
## An objective site the generator placed: its one tile, its slot role, and the cells reserved around it.

var cell := Vector2i.ZERO
var role: StringName = &""
var reserved: Array[Vector2i] = []


func to_dict() -> Dictionary:
	var cells: Array = []
	for c in reserved:
		cells.append([c.x, c.y])
	return {"cell": [cell.x, cell.y], "role": String(role), "reserved": cells}
