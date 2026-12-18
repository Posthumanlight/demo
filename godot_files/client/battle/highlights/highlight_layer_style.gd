class_name HighlightLayerStyle
extends Resource
## Look of one highlight layer (docs/design/combat-ui.md). Data; drawn by the overlay shader.

## AREA layers outline the border of the whole region; FOOTPRINT layers outline each unit separately.
enum Kind { AREA, FOOTPRINT }
enum Pattern { NONE, HATCH, DOTS }

@export var id: StringName
@export var kind: Kind = Kind.AREA
@export var fill := Color(0, 0, 0, 0)
@export var edge := Color(0, 0, 0, 0)
## Edge band width, as a fraction of a cell (0..0.25).
@export_range(0.0, 0.25) var edge_width := 0.0
@export var pattern: Pattern = Pattern.NONE
@export var pattern_color := Color(0, 0, 0, 0)
## The layer pulses (the chosen target, the ping).
@export var pulse := false
