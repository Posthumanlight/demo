class_name SandboxController
extends Node
## Sandbox interaction (docs/design/combat-map.md §14):
##   tap unit -> select (reach shown) -> tap reachable cell -> path preview -> tap it again -> move.
## Never edits sim state itself: moves go through BattleOrderProcessor and are animated from events.
## Taps come from InputEventMouseButton, which also covers touch via mouse emulation.

signal selection_changed(unit: BattleUnit)
signal order_rejected(message: String)

enum Mode { IDLE, SELECTED, PREVIEW, ANIMATING }

const TAP_SLOP_PX := 10.0

var show_zoc := false:
	set(value):
		show_zoc = value
		_refresh_highlights()

var _state: BattleState
var _services: BattleServices
var _units_view: UnitsView
var _highlights: HighlightView
var _camera: Camera3D

var _mode := Mode.IDLE
var _selected: BattleUnit
var _reach: Reachability
var _preview_anchor := Reachability.NO_ANCHOR
var _press_position := Vector2.ZERO
var _pressing := false


func setup(state: BattleState, services: BattleServices, units_view: UnitsView,
		highlights: HighlightView, camera: Camera3D) -> void:
	_state = state
	_services = services
	_units_view = units_view
	_highlights = highlights
	_camera = camera


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_press_position = button.position
		_pressing = true
	elif _pressing:
		_pressing = false
		if button.position.distance_to(_press_position) <= TAP_SLOP_PX:
			get_viewport().set_input_as_handled()
			_on_tap(button.position)


func deselect() -> void:
	if _mode == Mode.ANIMATING:
		return
	_selected = null
	_reach = null
	_preview_anchor = Reachability.NO_ANCHOR
	_mode = Mode.IDLE
	_refresh_highlights()
	selection_changed.emit(null)


func _on_tap(screen_position: Vector2) -> void:
	if _mode == Mode.ANIMATING or _state == null:
		return
	var cell := CellPicker.pick(_camera, screen_position, _state.grid)
	if cell == CellPicker.NO_CELL:
		deselect()
		return
	var unit_id := _state.occupancy.unit_at(cell)
	if unit_id != OccupancyMap.EMPTY:
		if _selected != null and unit_id == _selected.id:
			deselect()
		else:
			_select(_state.unit(unit_id))
		return
	if _selected != null:
		var anchor := _reach.best_stop_covering(cell)
		if anchor != Reachability.NO_ANCHOR:
			if _mode == Mode.PREVIEW and anchor == _preview_anchor:
				_confirm()
			else:
				_preview(anchor)
			return
	deselect()


func _select(unit: BattleUnit) -> void:
	_selected = unit
	_reach = _services.pathfinder.reachable(_state, unit)
	_preview_anchor = Reachability.NO_ANCHOR
	_mode = Mode.SELECTED
	_refresh_highlights()
	selection_changed.emit(unit)


func _preview(anchor: Vector2i) -> void:
	_preview_anchor = anchor
	_mode = Mode.PREVIEW
	_refresh_highlights()


func _confirm() -> void:
	var order := MoveOrder.new(_selected.id, _reach.path_to(_preview_anchor))
	var result := _services.processor.process(_state, order)
	if not result.is_ok():
		order_rejected.emit(result.message)
		deselect()
		return
	_mode = Mode.ANIMATING
	_highlights.clear_all()
	for event in result.events:
		if event is UnitMovedEvent:
			await _units_view.play_move(event as UnitMovedEvent)
	_mode = Mode.IDLE
	deselect()


func _refresh_highlights() -> void:
	if _highlights == null:
		return
	_highlights.clear_all()
	if _selected == null:
		return
	var size := _selected.size()
	var stop_cells := _footprint_union(_reach.stoppable_anchors(), size)
	var pass_anchors: Array[Vector2i] = []
	for anchor in _reach.reachable_anchors():
		if not _reach.can_stop_at(anchor):
			pass_anchors.append(anchor)
	var pass_cells := _footprint_union(pass_anchors, size, stop_cells)
	_highlights.show_cells(HighlightView.LAYER_REACH, stop_cells)
	_highlights.show_cells(HighlightView.LAYER_PASS_ONLY, pass_cells)
	_highlights.show_cells(HighlightView.LAYER_SELECTION, _selected.cells())
	if show_zoc:
		var zoc: Array[Vector2i] = []
		zoc.assign(ZoneOfControl.cells_for(_state, _selected.side).keys())
		_highlights.show_cells(HighlightView.LAYER_ZOC, zoc)
	if _mode == Mode.PREVIEW:
		var path := _reach.path_to(_preview_anchor)
		_highlights.show_cells(HighlightView.LAYER_PATH, _footprint_union(path, size))
		_highlights.show_cells(HighlightView.LAYER_TARGET, Footprint.cells(_preview_anchor, size))


## Union of the footprints at the given anchors, optionally minus cells already in `exclude`.
func _footprint_union(anchors: Array[Vector2i], size: int, exclude: Array[Vector2i] = []) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in exclude:
		seen[cell] = true
	var out: Array[Vector2i] = []
	for anchor in anchors:
		for cell in Footprint.cells(anchor, size):
			if not seen.has(cell):
				seen[cell] = true
				out.append(cell)
	return out
