class_name AdventureTerritory
extends RefCounted
## The land that one node controls. Its number is its place in AdventureMapDef.territories; its tiles are in the map's
## territory layer.

## Index into AdventureMapDef.regions.
var region := 0
## Object id of its city or control node.
var node_id := 0


func to_dict() -> Dictionary:
	return {"region": region, "node": node_id}


static func read(reader: JsonReader, region_count: int) -> AdventureTerritory:
	var out := new()
	out.region = reader.int_field("region", 0, region_count - 1)
	out.node_id = reader.int_field("node", 0, AdventureObject.MAX_ID)
	reader.finish()
	return out
