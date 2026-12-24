class_name IncomeBonusEffect
extends PassiveEffect
## The owner's resource sites in the same territory give `percent` more.

@export var percent := 0


func describe() -> String:
	return "+%d %% income from resource sites in this territory" % percent


func income_bonus_pct() -> int:
	return percent


func validate(_resource_ids: Array[StringName]) -> PackedStringArray:
	return PackedStringArray(["the income bonus must be >= 1 %"]) if percent < 1 else PackedStringArray()
