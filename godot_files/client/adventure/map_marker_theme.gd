class_name MapMarkerTheme
extends Resource
## The looks of every marker and region on the adventure-map preview.

## Key of the marker for neutral guards.
const GUARD := &"guard"

@export var styles: Array[MapMarkerStyle] = []
## For objects without a style of their own.
@export var fallback: MapMarkerStyle
## One per region in map order, repeated when there are more regions (MapOverlayView.MAX_COLORS at most).
@export var region_colors: Array[Color] = []


func has_style(key: StringName) -> bool:
	return styles.any(func(style: MapMarkerStyle) -> bool: return style.key == key)


func style_for(key: StringName) -> MapMarkerStyle:
	for style in styles:
		if style.key == key:
			return style
	return fallback


func region_color(region: int) -> Color:
	return region_colors[region % region_colors.size()]
