class_name DeploymentPanel
extends VBoxContainer
## The HUD panel of turn 0 (docs/design/deployment.md): which side deploys, a hint and Ready, plus the demo's
## army editor (unit type and side pickers, Add unit, Remove selected). Built in code. It only emits signals;
## BattleSandbox wires them to the DeploymentController and SandboxArmyEditor. Its developer widgets (the hint and the
## demo box) are listed by debug_widgets(); the HUD marks them (SandboxHud.mark_debug), so they follow the debug state.

signal ready_pressed
## Demo: add a stack of this unit type for this side.
signal add_requested(unit_id: StringName, side: int)
## Demo: remove the selected unit.
signal remove_requested

## Touch target height (the same as SandboxHud.BUTTON_HEIGHT).
const BUTTON_HEIGHT := 52
const HINT := "Tap a unit of this side, then a highlighted cell to move it. Press Ready when done."

var _side_label: Label
var _ready_button: Button
var _unit_ids: Array[StringName] = []
var _unit_index := 0
var _sides := PackedInt32Array()
var _side_index := 0
var _type_prev: Button
var _type_next: Button
var _type_label: Label
var _side_prev: Button
var _side_next: Button
var _demo_side_label: Label
var _add_button: Button
var _remove_button: Button
var _hint: Label
var _demo_box: VBoxContainer


func _init() -> void:
	var title := Label.new()
	title.text = "Deployment (turn 0)"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	_side_label = Label.new()
	add_child(_side_label)
	_hint = Label.new()
	_hint.text = HINT
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(200, 0)
	_hint.modulate = Color(1, 1, 1, 0.7)
	add_child(_hint)
	_ready_button = Button.new()
	_ready_button.text = "Ready"
	_ready_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_ready_button.pressed.connect(func() -> void: ready_pressed.emit())
	add_child(_ready_button)
	_build_demo_box()


## The developer widgets (docs/design/combat-ui.md §3): the hint and the demo army box. The panel does not mark them
## itself; its owner does (SandboxHud.mark_debug).
func debug_widgets() -> Array[Control]:
	return [_hint, _demo_box]


## Demo only: unit type ◀ ▶, side ◀ ▶, Add unit, Remove selected.
func _build_demo_box() -> void:
	var box := VBoxContainer.new()
	_demo_box = box
	add_child(box)
	box.add_child(HSeparator.new())
	var title := Label.new()
	title.text = "Demo army"
	box.add_child(title)
	var type_row := _picker_row(box)
	_type_prev = _small_button("◀", type_row, func() -> void: _step_unit(-1))
	_type_label = Label.new()
	_type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_row.add_child(_type_label)
	_type_next = _small_button("▶", type_row, func() -> void: _step_unit(1))
	var side_row := _picker_row(box)
	_side_prev = _small_button("◀", side_row, func() -> void: _step_side(-1))
	_demo_side_label = Label.new()
	_demo_side_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_side_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side_row.add_child(_demo_side_label)
	_side_next = _small_button("▶", side_row, func() -> void: _step_side(1))
	_add_button = Button.new()
	_add_button.text = "Add unit"
	_add_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_add_button.pressed.connect(func() -> void:
		if not _unit_ids.is_empty() and not _sides.is_empty():
			add_requested.emit(selected_unit_id(), selected_side()))
	box.add_child(_add_button)
	_remove_button = Button.new()
	_remove_button.text = "Remove selected"
	_remove_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_remove_button.pressed.connect(func() -> void: remove_requested.emit())
	box.add_child(_remove_button)
	_refresh_demo()


func _picker_row(box: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	box.add_child(row)
	return row


func _small_button(text: String, row: HBoxContainer, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(BUTTON_HEIGHT, BUTTON_HEIGHT)
	button.pressed.connect(on_pressed)
	row.add_child(button)
	return button


## The unit types the demo can add (sorted by the caller).
func set_unit_ids(ids: Array[StringName]) -> void:
	_unit_ids = ids.duplicate()
	_unit_index = 0
	_refresh_demo()


## The sides the demo can add to (the deploying sides); keeps the picked side if it is still listed.
func set_sides(sides: PackedInt32Array) -> void:
	var keep := selected_side()
	_sides = sides.duplicate()
	_side_index = maxi(_sides.find(keep), 0)
	_refresh_demo()


func select_unit_id(id: StringName) -> void:
	var index := _unit_ids.find(id)
	if index >= 0:
		_unit_index = index
		_refresh_demo()


func selected_unit_id() -> StringName:
	return _unit_ids[_unit_index] if not _unit_ids.is_empty() else &""


## The picked side, or 0 when there is none.
func selected_side() -> int:
	return _sides[_side_index] if not _sides.is_empty() else 0


func _step_unit(step: int) -> void:
	if not _unit_ids.is_empty():
		_unit_index = posmod(_unit_index + step, _unit_ids.size())
		_refresh_demo()


func _step_side(step: int) -> void:
	if not _sides.is_empty():
		_side_index = posmod(_side_index + step, _sides.size())
		_refresh_demo()


func _refresh_demo() -> void:
	_type_label.text = String(selected_unit_id()).capitalize() if not _unit_ids.is_empty() else "No unit types"
	_demo_side_label.text = "Side %d" % selected_side() if not _sides.is_empty() else "No side"


## Shows the side deploying now, in its colour.
func show_side(side: int, palette: SidePalette) -> void:
	_side_label.text = "Side %d deploys" % side
	_side_label.modulate = palette.color_for(side)
