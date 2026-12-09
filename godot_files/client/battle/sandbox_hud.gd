class_name SandboxHud
extends CanvasLayer
## Sandbox overlay: selected-unit info, ZoC toggle, deselect button, hint line.
## Built in code; anchored to the top-left so it works on phone and desktop aspect ratios.

signal zoc_toggled(enabled: bool)
signal deselect_pressed

const HINT := "Tap a unit to select it. Tap a green cell to preview the path, tap it again to move."

var _info: Label
var _status: Label


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(12, 12)
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(260, 0)
	panel.add_child(box)

	_info = Label.new()
	box.add_child(_info)

	var zoc := CheckButton.new()
	zoc.text = "Show enemy ZoC"
	zoc.toggled.connect(func(on: bool) -> void: zoc_toggled.emit(on))
	box.add_child(zoc)

	var deselect := Button.new()
	deselect.text = "Deselect"
	deselect.custom_minimum_size = Vector2(0, 44)
	deselect.pressed.connect(func() -> void: deselect_pressed.emit())
	box.add_child(deselect)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(260, 0)
	box.add_child(_status)

	show_unit(null)


func show_unit(unit: BattleUnit) -> void:
	_status.text = HINT
	if unit == null:
		_info.text = "No unit selected"
		return
	var d := unit.def
	var tags := ", ".join(PackedStringArray(d.tags)) if not d.tags.is_empty() else "-"
	_info.text = "%s  #%d\nSide %d\nSize %dx%d\nMove %d tiles (budget %d)\nMode: %s\nTags: %s" % [
		d.display_name, unit.id, unit.side, d.footprint_size, d.footprint_size,
		d.move, unit.move_budget(), d.movement_mode, tags]


func show_message(text: String) -> void:
	_status.text = text
