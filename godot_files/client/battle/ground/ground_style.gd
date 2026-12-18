class_name GroundStyle
extends Resource
## How far and in what terrain the ground continues past the board (docs/design/combat-ui.md §1.3).

## Terrain whose palette colour the apron (the non-playable ground) uses, so it looks like the board's base ground.
@export var apron_terrain: StringName = &"open"
## Cells of ground beyond every board edge. Enough that the screen is always full, at any camera pose.
@export var apron_cells: int = 48
