class_name AdventureObject
extends RefCounted
## One map object standing on the map. What it is and does is its MapObjectDef; who owns it is match state.

const MAX_ID := 1000000

## Shared sequence with guards, from 1.
var id := 0
var def_id: StringName
## Top-left tile of the footprint.
var anchor := Vector2i.ZERO
var territory := 0


func to_dict() -> Dictionary:
	return {"id": id, "def": String(def_id), "at": SimCodec.encode_cell(anchor), "territory": territory}


static func read(reader: JsonReader, size: Vector2i, territory_count: int) -> AdventureObject:
	var out := new()
	out.id = reader.int_field("id", 1, MAX_ID)
	out.def_id = reader.string_field("def")
	out.anchor = reader.cell_field("at", size)
	out.territory = reader.int_field("territory", 0, territory_count - 1)
	reader.finish()
	return out
