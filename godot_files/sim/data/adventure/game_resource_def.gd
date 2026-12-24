class_name GameResourceDef
extends Resource
## A stockpiled resource of the strategic layer: gold, metals, materials, food, manpower (items-and-map-sites.md §6).

@export var id: StringName
@export var display_name: String
## Its place in lists for the player, lowest first.
@export var order := 0


func validate() -> PackedStringArray:
	return PackedStringArray(["resource has an empty id"]) if id == &"" else PackedStringArray()
