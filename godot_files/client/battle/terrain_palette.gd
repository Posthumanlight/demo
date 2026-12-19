class_name TerrainPalette
extends Resource
## Visuals per terrain id (rules data stays in TerrainDef): colour and how many height levels its block rises.
## Placeholder until real tiles exist. Height is visual only: line of sight is TerrainDef.sight.

@export var colors: Dictionary[StringName, Color] = {
	&"open": Color(0.42, 0.55, 0.33),
	&"rough": Color(0.47, 0.38, 0.26),
	&"water": Color(0.2, 0.38, 0.62),
	&"low_wall": Color(0.55, 0.55, 0.58),
	&"high_wall": Color(0.38, 0.38, 0.42),
	&"forest": Color(0.16, 0.36, 0.18),
}
## Block height in levels (BoardCoords.HEIGHT_STEP each); terrain not listed is a flat tile.
@export var heights: Dictionary[StringName, int] = {
	&"low_wall": 1,
	&"high_wall": 2,
	&"forest": 1,
}
## Opacity per terrain (visual only); terrain not listed is opaque. Forest is passable, so it is see-through.
@export var alphas: Dictionary[StringName, float] = {
	&"forest": 0.45,
}
@export var fallback := Color(1.0, 0.0, 1.0)


func color_for(terrain_id: StringName) -> Color:
	return colors.get(terrain_id, fallback)


func height_for(terrain_id: StringName) -> int:
	return heights.get(terrain_id, 0)


func alpha_for(terrain_id: StringName) -> float:
	return alphas.get(terrain_id, 1.0)
