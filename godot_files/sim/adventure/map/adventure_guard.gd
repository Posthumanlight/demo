class_name AdventureGuard
extends RefCounted
## A neutral army that stands still and fights whoever comes next to it (items-and-map-sites.md §5).

const MAX_STRENGTH := 1000000

## Shared sequence with objects, from 1.
var id := 0
var cell := Vector2i.ZERO
## How strong it is. Which units that makes: GuardArmies.of.
var strength := 0
## An exact army, for hand-made maps; empty = made from the strength.
var stacks: Array[ArmyStack] = []
## The object it guards; 0 for the guard of a crossing.
var object_id := 0


func to_dict() -> Dictionary:
	return {"id": id, "at": SimCodec.encode_cell(cell), "strength": strength, "object": object_id,
			"stacks": stacks.map(func(stack: ArmyStack) -> Dictionary: return stack.to_dict())}


static func read(reader: JsonReader, size: Vector2i) -> AdventureGuard:
	var out := new()
	out.id = reader.int_field("id", 1, AdventureObject.MAX_ID)
	out.cell = reader.cell_field("at", size)
	out.strength = reader.int_field("strength", 0, MAX_STRENGTH)
	out.object_id = reader.int_field("object", 0, AdventureObject.MAX_ID)
	for part in reader.objects("stacks"):
		out.stacks.append(ArmyStack.read(part))
	reader.finish()
	return out
