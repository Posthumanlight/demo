class_name UnitPriceTable
extends UnitNumberTable
## What a mercenary of each unit type costs in gold: data/units/unit_prices.json, balanced by hand (docs/strategic design/armies.md
## §2).

const PATH := "res://data/units/unit_prices.json"


func _init() -> void:
	super("gold", "price", "unit prices")


## SimResult with the table; every mistake is reported with the unit's id.
static func parse(text: String) -> SimResult:
	return new().read(text)
