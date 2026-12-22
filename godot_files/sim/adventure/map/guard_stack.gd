class_name GuardStack
extends RefCounted
## A fixed unit stack of a guard.

const MAX_COUNT := 100000

var unit_id: StringName
var count := 1


func to_dict() -> Dictionary:
	return {"unit": String(unit_id), "count": count}


static func read(reader: JsonReader) -> GuardStack:
	var out := new()
	out.unit_id = reader.string_field("unit")
	out.count = reader.int_field("count", 1, MAX_COUNT)
	reader.finish()
	return out
