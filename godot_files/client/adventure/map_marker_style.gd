class_name MapMarkerStyle
extends Resource
## The look of one kind of map marker until there are models: a flat token with a letter, or with an icon.

enum Shape { DISC, SQUARE, DIAMOND, HEX }

## Map object id, or MapMarkerTheme.GUARD.
@export var key: StringName
@export var shape: Shape = Shape.DISC
@export var color := Color.WHITE
## One or two characters; not shown when there is an icon.
@export var letter := ""
## Square picture with transparency; replaces the letter.
@export var icon: Texture2D
