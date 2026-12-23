class_name DecorRule
extends Resource
## Decoration that grows on a terrain: how often, how many and how high (world-map-view.md §4).

## Id of the prop (PropLibrary).
@export var prop: StringName
## How many tiles of the terrain get it.
@export_range(1, 100) var chance_pct := 100
## Fewest and most on such a tile.
@export var count := Vector2i.ONE
## Lowest and highest, in world units.
@export var height := Vector2.ONE
## Keeps the middle of the tile free, for terrain that armies cross.
@export var near_edge := false
