class_name IconBadge
extends RefCounted
## A small text in the corner of a picture, e.g. how many.

const FONT_SIZE := 13
const COLOR := Color(0.03, 0.03, 0.05, 0.85)


static func add(picture: Control, text: String, corner: Control.LayoutPreset, color := COLOR) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	label.add_theme_stylebox_override("normal", style)
	picture.add_child(label)
	label.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 2)
	# Grow into the picture (if the text's size is only known once in the tree, it still stays in its corner).
	if corner == Control.PRESET_BOTTOM_RIGHT:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return label
