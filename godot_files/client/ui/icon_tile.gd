class_name IconTile
extends Panel
## A square with a picture, or with letters on a colour as long as there is no picture.

## Font size of the letters, as a share of the square.
const LETTER_SHARE := 0.42
const PICTURE_COLOR := Color(0.13, 0.14, 0.17)


## `color`: behind the letters; pictures lie on a dark square.
static func create(icon: Texture2D, letters: String, color: Color, side: int) -> IconTile:
	var tile := new()
	tile.custom_minimum_size = Vector2(side, side)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", HudColumn.flat_box(color if icon == null else PICTURE_COLOR, 0))
	if icon != null:
		tile._cover(picture(icon, side))
		return tile
	var label := Label.new()
	label.text = letters
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", roundi(side * LETTER_SHARE))
	tile._cover(label)
	return tile


## A picture scaled to `side`, smooth also when it is much larger.
static func picture(icon: Texture2D, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = icon
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(side, side)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _cover(content: Control) -> void:
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(content)
