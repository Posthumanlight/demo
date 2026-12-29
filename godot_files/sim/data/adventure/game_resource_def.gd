class_name GameResourceDef
extends Resource
## A stockpiled resource of the strategic layer: gold, metals, materials, food, manpower (items-and-map-sites.md §6).

@export var id: StringName
@export var display_name: String
## Its place in lists for the player, lowest first.
@export var order := 0
## What one unit is worth in gold (docs/strategic design/resources-and-economy.md §2).
@export var value := 1
## Whether markets trade it.
@export var tradable := true


func validate() -> PackedStringArray:
	if id == &"":
		return PackedStringArray(["resource has an empty id"])
	return PackedStringArray(["resource '%s': the value must be >= 1" % id]) if value < 1 else PackedStringArray()
