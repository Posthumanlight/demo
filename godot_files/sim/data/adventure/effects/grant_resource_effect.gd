class_name GrantResourceEffect
extends VisitEffect
## The visitor's player gains `amount` of `resource` once.

@export var resource: StringName
@export var amount := 0


func describe() -> String:
	return "Visit: %d %s" % [amount, resource]


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	return check_amount(resource, amount, resource_ids)
