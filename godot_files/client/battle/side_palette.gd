class_name SidePalette
extends Resource
## Colour per side id. Cycles if there are more sides than colours.

@export var colors: Array[Color] = [
	Color(0.2, 0.45, 0.9),
	Color(0.25, 0.75, 0.85),
	Color(0.85, 0.25, 0.2),
	Color(0.9, 0.7, 0.15),
	Color(0.6, 0.3, 0.8),
]


func color_for(side: int) -> Color:
	return colors[posmod(side - 1, colors.size())]
