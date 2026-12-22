class_name RegionSpec
extends RefCounted
## One region of a world template (strategic-map-generation.md §3): what the author asks for, not a place on a map yet.

const MAX_CITIES := 3
const MAX_NODES := 12

var id: StringName
var name: String
## Rough centre, in percent of the map.
var at := Vector2i.ZERO
## Player slot 1, 2, …; 0 = neutral.
var start := 0
var cities := 0
## Control nodes [min, max], rolled per map.
var nodes := Vector2i.ZERO
var theme: StringName
var content: StringName
var guard := 0


static func read(reader: JsonReader) -> RegionSpec:
	var out := new()
	out.id = reader.string_field("id")
	out.name = reader.string_field("name")
	out.at = reader.point_field("at", 0, 100)
	out.start = reader.int_field("start", 1, AdventureRegion.MAX_PLAYERS, 0)
	out.cities = reader.int_field("cities", 0, MAX_CITIES)
	out.nodes = reader.range_field("nodes", 0, MAX_NODES)
	out.theme = reader.string_field("theme")
	out.content = reader.string_field("content")
	out.guard = reader.int_field("guard", 0, AdventureRegion.MAX_GUARD_LEVEL)
	reader.finish()
	return out


func is_start() -> bool:
	return start > 0


## Walkable tiles it needs with that many control nodes.
func land(node_count: int, tuning: WorldGenTuning) -> int:
	return cities * tuning.city_tiles + node_count * tuning.node_tiles
