class_name MapOverlayView
extends Node3D
## Drawn over the ground of the adventure map: the tile grid, a tint per region, thin lines between territories and thick
## ones between regions. One quad drawn by map_overlay.gdshader from a per-tile picture.

const SHADER := preload("res://client/adventure/map_overlay.gdshader")
## Size of the shader's colour array.
const MAX_COLORS := 16

## How strongly regions are tinted: from nothing up close to WorldLook.FULL_TINT in the strategic look. The borders on
## impassable land appear with it.
var region_fill := 0.0:
	set(value):
		region_fill = value
		_material.set_shader_parameter(&"region_fill", value)

## Thin lines around the tiles an army can stand on.
var show_grid := true:
	set(value):
		show_grid = value
		_material.set_shader_parameter(&"show_grid", value)

var _material := ShaderMaterial.new()
var _image: Image


func _init() -> void:
	_material.shader = SHADER
	_material.render_priority = RenderOrder.OVERLAY
	_material.set_shader_parameter(&"full_fill", WorldLook.FULL_TINT)
	_material.set_shader_parameter(&"region_fill", region_fill)
	_material.set_shader_parameter(&"show_grid", show_grid)


func build(map: AdventureMapDef, theme: MapMarkerTheme) -> void:
	NodeChildren.clear(self)
	_image = _picture(map)
	var colors := PackedColorArray()
	for color in theme.region_colors:
		colors.append(color)
	var count := mini(colors.size(), MAX_COLORS)
	colors.resize(MAX_COLORS)
	_material.set_shader_parameter(&"cells", ImageTexture.create_from_image(_image))
	_material.set_shader_parameter(&"map_size", map.size)
	_material.set_shader_parameter(&"region_colors", colors)
	_material.set_shader_parameter(&"color_count", count)
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = OverlaySurface.build_size(map.size)
	surface.material_override = _material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


## One pixel per tile: red = territory + 1, green = region + 1, blue = 255 where one can walk.
func cells_image() -> Image:
	return _image


func shader_value(parameter: StringName) -> Variant:
	return _material.get_shader_parameter(parameter)


## Impassable tiles count to the nearest territory here, so that borders run along the middle of the ridges.
static func _picture(map: AdventureMapDef) -> Image:
	var nearest := AdventureMapGraph.nearest_territory(map.size, map.territory)
	var bytes := PackedByteArray()
	bytes.resize(map.territory.size() * 3)
	for tile in nearest.size():
		var owner := nearest[tile]
		if owner == AdventureMapDef.NO_TERRITORY:
			continue
		bytes[tile * 3] = owner + 1
		bytes[tile * 3 + 1] = map.territories[owner].region + 1
		bytes[tile * 3 + 2] = 255 if map.territory[tile] != AdventureMapDef.NO_TERRITORY else 0
	return Image.create_from_data(map.size.x, map.size.y, false, Image.FORMAT_RGB8, bytes)
