class_name TerritoryContentDef
extends Resource
## Which objects one territory gets (strategic-map-generation.md §5.2). Counts are [min, max], rolled per territory.

@export var sites := Vector2i.ZERO
@export var buildings := Vector2i.ZERO
@export var pickups := Vector2i.ZERO
## Percent of the territory's objects (without the node) that get a guard, the most valuable first.
@export_range(0, 100) var guarded_pct := 0
## Object ids that are always there; they count toward their category's number.
@export var required: Array[StringName] = []


## The rolled range of a category (nodes have none).
func count_range(category: MapObjectDef.Category) -> Vector2i:
	match category:
		MapObjectDef.Category.SITE:
			return sites
		MapObjectDef.Category.BUILDING:
			return buildings
		MapObjectDef.Category.PICKUP:
			return pickups
	return Vector2i.ZERO


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	for counts: Vector2i in [sites, buildings, pickups]:
		if counts.x < 0 or counts.x > counts.y:
			problems.append("counts must be [min, max] with 0 <= min <= max, got %s" % counts)
	return problems
