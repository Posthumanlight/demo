class_name DailyIncomeEffect
extends PassiveEffect
## The owner gains `amount` of `resource` at every day end.

@export var resource: StringName
@export var amount := 0


func describe() -> String:
	return "%d %s per day" % [amount, resource]


func daily_income() -> Dictionary[StringName, int]:
	return {resource: amount}


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	return check_amount(resource, amount, resource_ids)
