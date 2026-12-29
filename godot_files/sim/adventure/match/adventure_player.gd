class_name AdventurePlayer
extends RefCounted
## A player of a match on the adventure map: what is in stock.

## The start slot: 1, 2, …
var id := 0

var _stock: Dictionary[StringName, int] = {}


static func create(p_id: int, resources: Dictionary[StringName, int]) -> AdventurePlayer:
	var out := new()
	out.id = p_id
	out._stock = resources.duplicate()
	return out


func amount(resource: StringName) -> int:
	return _stock.get(resource, 0)


func gain(resource: StringName, count: int) -> void:
	_stock[resource] = amount(resource) + count


## Whether all of this is in stock.
func can_pay(costs: Dictionary[StringName, int]) -> bool:
	return costs.keys().all(func(resource: StringName) -> bool: return amount(resource) >= costs[resource])


## Expects that the player can pay it.
func pay(costs: Dictionary[StringName, int]) -> void:
	for resource in costs:
		gain(resource, -costs[resource])


func to_dict() -> Dictionary:
	var names := _stock.keys().map(func(resource: StringName) -> String: return String(resource))
	names.sort()
	return {"id": id, "stock": names.map(func(resource: String) -> Dictionary:
		return {"resource": resource, "amount": _stock[StringName(resource)]})}


static func read(reader: JsonReader, rules: AdventureRules) -> AdventurePlayer:
	var out := new()
	out.id = reader.int_field("id", 1, AdventureRegion.MAX_PLAYERS)
	for part in reader.objects("stock"):
		var resource := StringName(part.string_field("resource"))
		if resource != &"" and rules.resource(resource) == null:
			part.fail("resource", "unknown resource '%s'" % resource)
		out._stock[resource] = part.int_field("amount", 0, 1 << 50)
		part.finish()
	reader.finish()
	return out
