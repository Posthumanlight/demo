class_name MapMarkerTheme
extends Resource
## The looks of everything that stands on the adventure map, and the colours of its regions.

## Keys of what is no map object: neutral guards, and the heroes that stand in until there are armies.
const GUARD := &"guard"
const HERO := &"hero"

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
