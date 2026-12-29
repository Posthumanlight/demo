class_name ModalPanel
extends CanvasLayer
## A panel in the middle of the screen over whatever is shown: the display options, a question, a window on the adventure map
## (docs/ui/match-screen.md §4). The screen behind is dimmed and gets no taps, clicks or wheel. Close or Esc closes it. What is
## in it: override `_fill`.

## It is about to go away.
signal closed
## Only of a question (`ask`): the player agreed.
signal confirmed

## Above the HUDs (layer 1).
const LAYER := 10
const DIM := Color(0, 0, 0, 0.5)
## Lighter than the HUD's panels and not see-through: the HUD lies right behind it, and its dark buttons must stand out.
const PANEL_COLOR := Color(0.2, 0.22, 0.26)
const PANEL_PADDING := 16
const TITLE_FONT_SIZE := 20
const SPACING := 12
## Wraps longer texts; fits UiScale.MIN_CANVAS_WIDTH.
const TEXT_WIDTH := 420

## Set it before the panel enters the tree.
var title := ""
var close_text := "Close"

var _frame := PanelContainer.new()
var _box := VBoxContainer.new()
var _heading := Label.new()
var _buttons := HBoxContainer.new()
var _is_closed := false


## A question over `parent`: `yes` emits `confirmed` and closes, "Cancel" only closes.
static func ask(parent: Node, question: String, yes: String) -> ModalPanel:
	var panel := new()
	panel.title = question
	panel.close_text = "Cancel"
	parent.add_child(panel)
	panel._add_button(yes, func() -> void:
		panel.confirmed.emit()
		panel.close())
	return panel


## Everything belongs to the panel from the start, so a panel that never got on screen leaves nothing behind.
func _init() -> void:
	layer = LAYER
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	# By default a control lets the wheel through even when it stops clicks; it would zoom the map behind the panel.
	dim.mouse_force_pass_scroll_events = false
	# Like the HUD: no keyboard focus (docs/combat design/camera.md).
	dim.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(centre)
	_frame.add_theme_stylebox_override("panel", HudColumn.flat_box(PANEL_COLOR, PANEL_PADDING))
	centre.add_child(_frame)
	_box.add_theme_constant_override("separation", SPACING)
	_frame.add_child(_box)
	_heading.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	_box.add_child(_heading)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(_buttons)


func _ready() -> void:
	_heading.text = title
	TouchButton.make(close_text, close, _buttons)
	_fill(_box)
	_box.move_child(_buttons, -1)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _is_closed:
		return
	_is_closed = true
	closed.emit()
	queue_free()


## The visible panel (without the dimmed screen around it).
func frame() -> PanelContainer:
	return _frame


## Adds what the panel shows between its title and its buttons.
func _fill(_box: Container) -> void:
	pass


static func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	return label


## In front of the close button.
func _add_button(text: String, pressed: Callable) -> Button:
	var button := TouchButton.make(text, pressed, _buttons)
	_buttons.move_child(button, 0)
	return button
