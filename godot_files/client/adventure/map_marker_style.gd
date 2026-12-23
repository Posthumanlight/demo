class_name MapMarkerStyle
extends Resource
## The look of one kind of thing on the adventure map: a block of its real size with a letter or an icon, or a model; and
## a flat token in the strategic view (docs/strategic design/world-map-view.md §1).

enum Shape { DISC, SQUARE, DIAMOND, HEX }

## Map object id, MapMarkerTheme.GUARD or MapMarkerTheme.HERO.
@export var key: StringName
@export var shape: Shape = Shape.DISC
@export var color := Color.WHITE
## One or two characters; not shown when there is an icon.
@export var letter := ""
## Square picture with transparency; replaces the letter.
@export var icon: Texture2D

@export_group("Real size")
## World units (tiles) from the ground to the highest point.
@export var height := 1.0
## Share of the footprint's width that is covered.
@export_range(0.1, 1.0) var fill := 0.9
## Share of the footprint's width that reaches the full height; less than 1 makes low walls around a keep.
@export_range(0.1, 1.0) var core := 1.0
## Height of the walls around the keep.
@export var base_height := 0.5
## Replaces the block, scaled to `height`. Its front is +Z, its feet stand at y = 0.
@export var model: PackedScene
