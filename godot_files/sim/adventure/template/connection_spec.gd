class_name ConnectionSpec
extends RefCounted
## Two regions of a world template joined by one or two crossings.

const MAX_CROSSINGS := 2

## Region indices.
var from := 0
var to := 0
var crossings := 1
var guard := 0


## `region_index`: region id -> index. An unknown region is reported on the reader.
static func read(reader: JsonReader, region_index: Dictionary[StringName, int]) -> ConnectionSpec:
	var out := new()
	out.from = _read_region(reader, "from", region_index)
	out.to = _read_region(reader, "to", region_index)
	out.crossings = reader.int_field("crossings", 1, MAX_CROSSINGS)
	out.guard = reader.int_field("guard", 0, AdventureRegion.MAX_GUARD_LEVEL)
	reader.finish()
	return out


static func _read_region(reader: JsonReader, key: String, region_index: Dictionary[StringName, int]) -> int:
	var id := reader.string_field(key)
	if id != "" and not region_index.has(StringName(id)):
		reader.fail(key, "unknown region '%s'" % id)
	return region_index.get(StringName(id), 0)
