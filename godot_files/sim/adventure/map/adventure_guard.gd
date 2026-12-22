class_name AdventureGuard
extends RefCounted
## A neutral army that stands still and fights whoever comes next to it (items-and-map-sites.md §5).

const MAX_STRENGTH := 1000000

## Shared sequence with objects, from 1.
var id := 0
var cell := Vector2i.ZERO
## How strong it is; its army is made from this when the match starts, unless `stacks` names it.
var strength := 0
var stacks: Array[GuardStack] = []
## The object it guards; 0 for the guard of a crossing.
var object_id := 0


func to_dict() -> Dictionary:
	return {"id": id, "at": SimCodec.encode_cell(cell), "strength": strength, "object": object_id,
			"stacks": stacks.map(func(stack: GuardStack) -> Dictionary: return stack.to_dict())}


static func read(reader: JsonReader, size: Vector2i) -> AdventureGuard:
	var out := new()
	out.id = reader.int_field("id", 1, AdventureObject.MAX_ID)
	out.cell = reader.cell_field("at", size)
	out.strength = reader.int_field("strength", 0, MAX_STRENGTH)
	out.object_id = reader.int_field("object", 0, AdventureObject.MAX_ID)
	for part in reader.objects("stacks"):
		out.stacks.append(GuardStack.read(part))
	reader.finish()
	return out
