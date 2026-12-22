class_name RegionContentDef
extends Resource
## A content profile: what the territories of a region hold (strategic-map-generation.md §5.2). Templates name it.

@export var id: StringName
## Territories of control nodes.
@export var node: TerritoryContentDef
## Territories of cities.
@export var city: TerritoryContentDef


func for_territory(is_city: bool) -> TerritoryContentDef:
	return city if is_city else node
