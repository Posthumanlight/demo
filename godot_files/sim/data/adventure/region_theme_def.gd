class_name RegionThemeDef
extends Resource
## How a region looks: its terrain mix (strategic-map-generation.md §5.1). Patch percentages are exact on generated maps;
## barrier percentages are targets, because a barrier is one thing along its whole length.

const MAX_PATCHES_PCT := 60

@export var id: StringName
@export var display_name: String
## Terrain of open land.
@export var base: StringName
## Terrain id -> percent of the region's open tiles painted with it instead of the base.
@export var patches: Dictionary[StringName, int] = {}
## Barriers: impassable terrain id -> percent of the region's blocked tiles; adds up to 100.
@export var ridge: Dictionary[StringName, int] = {}


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("a theme has an empty id")
	var patch_sum := _sum(patches)
	if patch_sum > MAX_PATCHES_PCT:
		errors.append("theme '%s': patches add up to %d %%, at most %d %% allowed" % [id, patch_sum, MAX_PATCHES_PCT])
	var ridge_sum := _sum(ridge)
	if ridge_sum != 100:
		errors.append("theme '%s': ridges add up to %d %%, expected 100 %%" % [id, ridge_sum])
	return errors


static func _sum(shares: Dictionary[StringName, int]) -> int:
	var total := 0
	for terrain in shares:
		total += shares[terrain]
	return total
