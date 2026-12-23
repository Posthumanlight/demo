class_name TerrainLook
extends Resource
## How one terrain looks on the adventure map (world-map-view.md §4).

## MOUNTAIN rises, everything else is flat. WATER covers its ground. ROAD is a strip over the region's own land.
enum Shape { LAND, ROAD, WATER, MOUNTAIN }

## Id of the adventure terrain.
@export var terrain: StringName
## One of the style's ground layers.
@export var ground: StringName
@export var shape := Shape.LAND
@export var decor: Array[DecorRule] = []
