class_name HandoverPanel
extends CanvasLayer
## The curtain between two players on one device (docs/ui/match-screen.md §5): it covers everything until the next player is
## ready.

signal started

## Above everything else, windows included.
const LAYER := 20
const COLOR := Color(0.07, 0.08, 0.1)
const TITLE_FONT_SIZE := 34
const TEXT_WIDTH := 520
const SPACING := 18
const CHIP := Vector2(64, 8)

var _cover := ColorRect.new()


static func open_over(parent: Node, title: String, message: String, color: Color) -> HandoverPanel:
	var panel := new()
	panel._build(title, message, color)
	parent.add_child(panel)
	return panel


func covers(area: Rect2) -> bool:
	return _cover.color.a == 1.0 and _cover.get_global_rect().encloses(area)


func _build(title: String, message: String, color: Color) -> void:
	layer = LAYER
	_cover.color = COLOR
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_force_pass_scroll_events = false
	_cover.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	add_child(_cover)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(centre)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", SPACING)
	centre.add_child(box)
	var chip := ColorRect.new()
	chip.color = color
	chip.custom_minimum_size = CHIP
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(chip)
	for text: String in [title, message]:
		if text.is_empty():
			continue
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
		if text == title:
			label.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
		box.add_child(label)
	var start := TouchButton.solid(TouchButton.make("Start turn", _start, box), TouchButton.ACCENT)
	start.custom_minimum_size.x = MatchHud.END_TURN_SIZE.x
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _start() -> void:
	started.emit()
	queue_free()
