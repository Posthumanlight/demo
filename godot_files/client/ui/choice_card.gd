class_name ChoiceCard
extends PanelContainer
## One of several things to choose from: a picture (an IconTile of TILE) and a title, what it does, and the button that takes it.

## Four side by side fit UiScale.MIN_CANVAS_WIDTH.
const WIDTH := 164
const PADDING := 10
const TILE := 44
const TEXT_FONT_SIZE := 14
const COLOR := TouchButton.IN_WINDOW


static func create(picture: Control, title: String, text: String, button_text: String, pressed: Callable) -> ChoiceCard:
	var card := new()
	card.add_theme_stylebox_override("panel", HudColumn.flat_box(COLOR, PADDING))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	top.add_child(picture)
	top.add_child(_label(title, WIDTH - TILE - 8))
	var body := _label(text, WIDTH)
	body.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	body.modulate.a = 0.85
	body.visible = text != ""
	# The buttons of cards side by side are in one line.
	(body if body.visible else top as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	TouchButton.solid(TouchButton.make(button_text, pressed, box), TouchButton.ACCENT)
	return card


static func _label(text: String, width: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label
