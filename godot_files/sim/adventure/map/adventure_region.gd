class_name AdventureRegion
extends RefCounted
## A named part of the adventure map: a group of territories, walled off except at its crossings (adventure-map.md §2).

const MAX_GUARD_LEVEL := 5
const MAX_PLAYERS := 16

var id: StringName
var name: String
## RegionThemeDef and RegionContentDef ids it was made from.
var theme: StringName
var content: StringName
var guard_level := 0
## The player who starts here (1, 2, …); 0 = nobody.
var start_slot := 0


func to_dict() -> Dictionary:
	return {"id": String(id), "name": name, "theme": String(theme), "content": String(content), "guard": guard_level,
			"start": start_slot}


static func read(reader: JsonReader) -> AdventureRegion:
	var out := new()
	out.id = reader.string_field("id")
	out.name = reader.string_field("name")
	out.theme = reader.string_field("theme")
	out.content = reader.string_field("content")
	out.guard_level = reader.int_field("guard", 0, MAX_GUARD_LEVEL)
	out.start_slot = reader.int_field("start", 0, MAX_PLAYERS)
	reader.finish()
	return out


## Start slots must be exactly 1, 2, … without gaps or repeats (none at all is fine here).
static func start_slot_errors(slots: PackedInt32Array) -> PackedStringArray:
	var sorted := slots.duplicate()
	sorted.sort()
	for i in sorted.size():
		if sorted[i] != i + 1:
			return PackedStringArray([
				"start positions must be 1, 2, …, found %s" % ", ".join(Array(sorted).map(str))])
	return PackedStringArray()
