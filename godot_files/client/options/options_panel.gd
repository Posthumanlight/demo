class_name OptionsPanel
extends CanvasLayer
## The display options over the current screen (docs/ui/display-options.md): window, window size and UI size as rows of
## buttons, applied as soon as one is pressed. The screen behind is dimmed and gets no taps, clicks or wheel. Buttons
## rather than a slider: the panel itself changes size with the UI.

## Above the HUDs (layer 1).
const LAYER := 10
const DIM := Color(0, 0, 0, 0.5)
## Lighter than the HUD's panels and not see-through: the HUD lies right behind it, and its dark buttons must stand out.
const PANEL_COLOR := Color(0.2, 0.22, 0.26)
const CHOSEN_COLOR := Color(0.13, 0.4, 0.68)
const PANEL_PADDING := 16
const BUTTON_PADDING := 4
## Width of a row of choices before it wraps; the panel fits UiScale.MIN_CANVAS_WIDTH.
const ROW_WIDTH := 460
const TITLE_FONT_SIZE := 20
const SPACING := 12
const LIMIT_TEXT := "This window fits up to %d%%."

var _options: DisplayOptions
var _frame := PanelContainer.new()
var _rows := GridContainer.new()
## Choice -> its button, per row; without the window rows on a phone.
var _modes: Dictionary[bool, Button] = {}
var _sizes: Dictionary[Vector2i, Button] = {}
var _percents: Dictionary[int, Button] = {}
var _limit := Label.new()


## Shows the options over a scene of the game until the player closes them.
static func open_over(scene: Node) -> OptionsPanel:
	var panel := new()
	panel._options = DisplayOptions.in_tree(scene.get_tree())
	scene.add_child(panel)
	return panel


func _ready() -> void:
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
	_frame.add_theme_stylebox_override("panel", _box(PANEL_COLOR, PANEL_PADDING))
	centre.add_child(_frame)
	var box := VBoxContainer.new()
	_frame.add_child(box)
	var title := Label.new()
	title.text = "Options"
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	box.add_child(title)
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", SPACING)
	_rows.add_theme_constant_override("v_separation", SPACING)
	box.add_child(_rows)
	_add_rows()
	var close := _make_button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(close)
	_options.changed.connect(_refresh)
	# The limit of the UI size depends on the window.
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


## The visible panel (without the dimmed screen around it).
func frame() -> PanelContainer:
	return _frame


func limit_label() -> Label:
	return _limit


func _add_rows() -> void:
	if not _options.is_mobile:
		var modes := _add_row("Window")
		for fullscreen: bool in [false, true]:
			_modes[fullscreen] = _add_choice(modes, "Fullscreen" if fullscreen else "Windowed",
					_options.set_fullscreen.bind(fullscreen))
		var sizes := _add_row("Window size")
		for size in _options.window_sizes():
			_sizes[size] = _add_choice(sizes, "%d×%d" % [size.x, size.y], _options.set_window_size.bind(size))
	var percents := _add_row("UI size")
	for percent in UiScale.choices(_options.is_mobile):
		_percents[percent] = _add_choice(percents, "Auto" if percent == UiScale.AUTO else "%d%%" % percent,
				_options.set_ui_percent.bind(percent))
	percents.add_sibling(_limit)


## A name and, beside it, room for its choices.
func _add_row(text: String) -> Container:
	var label := Label.new()
	label.text = text
	_rows.add_child(label)
	var column := VBoxContainer.new()
	_rows.add_child(column)
	var choices := HFlowContainer.new()
	choices.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	column.add_child(choices)
	return choices


func _add_choice(row: Container, text: String, pressed: Callable) -> Button:
	var button := _make_button(text, pressed)
	button.toggle_mode = true
	for state: StringName in [&"pressed", &"hover_pressed"]:
		button.add_theme_stylebox_override(state, _box(CHOSEN_COLOR, BUTTON_PADDING))
	row.add_child(button)
	return button


func _make_button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(HudColumn.TOUCH_HEIGHT, HudColumn.TOUCH_HEIGHT)
	button.pressed.connect(pressed)
	return button


static func _box(color: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(HudColumn.PANEL_RADIUS)
	style.set_content_margin_all(padding)
	return style


## Shows what is in force.
func _refresh() -> void:
	var settings := _options.settings
	_mark(_modes, settings.fullscreen)
	if not _sizes.is_empty():
		_mark(_sizes, DisplaySettings.fitting(settings.window_size, _sizes.keys()[-1]))
	for button: Button in _sizes.values():
		button.disabled = settings.fullscreen
	_mark(_percents, settings.ui_percent)
	_limit.visible = _options.is_ui_limited()
	_limit.text = LIMIT_TEXT % _options.largest_ui_percent()


static func _mark(buttons: Dictionary, chosen: Variant) -> void:
	for choice: Variant in buttons:
		(buttons[choice] as Button).set_pressed_no_signal(choice == chosen)
