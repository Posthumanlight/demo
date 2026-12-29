class_name UnitPowerTable
extends UnitNumberTable
## What one creature of each unit type is worth: data/units/unit_power.json, balanced by hand (docs/strategic design/neutrals.md
## §2). Nothing derives it from the stats while the game runs.

const PATH := "res://data/units/unit_power.json"


func _init() -> void:
	super("power", "power", "unit power")


## SimResult with the table; every mistake is reported with the unit's id.
static func parse(text: String) -> SimResult:
	return new().read(text)


## 0 for a unit that isn't listed.
func power_of(id: StringName) -> int:
	return number_of(id)
