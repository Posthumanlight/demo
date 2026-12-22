class_name MapObjectEffect
extends Resource
## One thing a map object does (items-and-map-sites.md §4). Data only for now: it describes and checks itself; running
## it comes with the match state. Extend PassiveEffect or VisitEffect, not this class, so that an effect can only be
## put in the slot it is meant for.


## One line for the player.
func describe() -> String:
	push_error("MapObjectEffect.describe must be overridden")
	return ""


## Problems with this effect's values; the object adds its own name.
func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray()


## Shared check of effects that name a resource and an amount.
static func check_amount(resource: StringName, amount: int, resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := PackedStringArray()
	if not resource_ids.has(resource):
		errors.append("unknown resource '%s'" % resource)
	if amount < 1:
		errors.append("the amount of %s must be >= 1" % resource)
	return errors
