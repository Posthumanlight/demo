class_name TerrainPalette
extends Resource
## Visual colour per terrain id (rules data stays in TerrainDef). Placeholder until real tiles exist.

@export var colors: Dictionary[StringName, Color] = {
	&"open": Color(0.42, 0.55, 0.33),
	&"rough": Color(0.47, 0.38, 0.26),
	&"water": Color(0.2, 0.38, 0.62),
	&"low_wall": Color(0.55, 0.55, 0.58),
	&"high_wall": Color(0.38, 0.38, 0.42),
}
@export var fallback := Color(1.0, 0.0, 1.0)


func color_for(terrain_id: StringName) -> Color:
	return colors.get(terrain_id, fallback)
