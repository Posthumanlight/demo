class_name ResourceAmounts
extends RefCounted
## Resource id -> amount in serialized form, for events.


static func encode(amounts: Dictionary[StringName, int]) -> Dictionary:
	var out := {}
	for resource in amounts:
		out[String(resource)] = amounts[resource]
	return out


static func decode(data: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for resource: String in data:
		out[StringName(resource)] = int(data[resource])
	return out
