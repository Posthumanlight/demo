class_name ArmyStack
extends RefCounted
## One stack of an army on the adventure map: a unit type and how many of them.

## Places in an army, a guard's like a hero's.
const MAX_STACKS := 7
const MAX_COUNT := 100000

var unit_id: StringName
var count := 1


static func create(p_unit_id: StringName, p_count: int) -> ArmyStack:
	var out := new()
	out.unit_id = p_unit_id
	out.count = p_count
	return out


func to_dict() -> Dictionary:
	return {"unit": String(unit_id), "count": count}


static func read(reader: JsonReader) -> ArmyStack:
	var out := new()
	out.unit_id = reader.string_field("unit")
	out.count = reader.int_field("count", 1, MAX_COUNT)
	reader.finish()
	return out
