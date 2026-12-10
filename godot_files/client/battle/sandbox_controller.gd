class_name SandboxController
extends Node
## Sandbox interaction (docs/design/combat-map.md §14, attacks-and-damage.md §4.4):
##   tap unit -> select (reach and attackable enemies shown)
##   tap reachable cell -> path preview -> tap it again -> move
##   tap enemy -> attack preview (approach path + damage preview) -> tap it again -> move if needed, attack
## Never edits sim state itself: actions go through BattleOrderProcessor and are animated from events.
## Taps come from InputEventMouseButton, which also covers touch via mouse emulation.

signal selection_changed(unit: BattleUnit)
signal order_rejected(message: String)
signal attack_previewed(preview: DamagePreview)

enum Mode { IDLE, SELECTED, PREVIEW, ATTACK_PREVIEW, ANIMATING }

const TAP_SLOP_PX := 10.0
const NO_TARGET := -1

var show_zoc := false:
	set(value):
		show_zoc = value
		_refresh_highlights()

var _state: BattleState
var _services: BattleServices
var _events: BattleEventPlayer
var _highlights: HighlightView
var _camera: Camera3D

var _mode := Mode.IDLE
var _selected: BattleUnit
var _reach: Reachability
var _preview_anchor := Reachability.NO_ANCHOR
var _attack_target_id := NO_TARGET
var _attack_plan: AttackPlanner.Plan
var _press_position := Vector2.ZERO
var _pressing := false


func setup(state: BattleState, services: BattleServices, events: BattleEventPlayer,
		highlights: HighlightView, camera: Camera3D) -> void:
	_state = state
	_services = services
	_events = events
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
	_clear_previews()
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
		var tapped := _state.unit(unit_id)
		if _selected != null and unit_id == _selected.id:
			deselect()
		elif _selected != null and _state.relations.is_hostile(_selected.side, tapped.side):
			_on_enemy_tapped(tapped)
		else:
			_select(tapped)
		return
	if _selected != null:
		var anchor := _reach.best_stop_covering(cell)
		if anchor != Reachability.NO_ANCHOR:
			if _mode == Mode.PREVIEW and anchor == _preview_anchor:
				_confirm([MoveOrder.new(_selected.id, _reach.path_to(_preview_anchor))])
			else:
				_preview_move(anchor)
			return
	deselect()


func _select(unit: BattleUnit) -> void:
	_selected = unit
	_reach = _services.pathfinder.reachable(_state, unit)
	_clear_previews()
	_mode = Mode.SELECTED
	_refresh_highlights()
	selection_changed.emit(unit)


func _preview_move(anchor: Vector2i) -> void:
	_clear_previews()
	_preview_anchor = anchor
	_mode = Mode.PREVIEW
	_refresh_highlights()


func _on_enemy_tapped(target: BattleUnit) -> void:
	if _mode == Mode.ATTACK_PREVIEW and target.id == _attack_target_id:
		var orders := []
		if not _attack_plan.path.is_empty():
			orders.append(MoveOrder.new(_selected.id, _attack_plan.path))
		orders.append(AttackOrder.new(_selected.id, target.id))
		_confirm(orders)
		return
	var plan := AttackPlanner.plan(_state, _services.pathfinder, _selected, target)
	if not plan.ok:
		order_rejected.emit(plan.message)
		return
	_clear_previews()
	_attack_plan = plan
	_attack_target_id = target.id
	_mode = Mode.ATTACK_PREVIEW
	_refresh_highlights()
	var profile := BasicAttack.profile_for(_selected)
	attack_previewed.emit(DamageCalculator.preview(DamageRequest.for_attack(_selected, target, profile)))


## Submits the orders in sequence (stopping at the first rejection), plays every resulting event,
## then reselects the acting unit if it is still alive.
## orders is an untyped Array of BattleOrder on purpose: a typed Array[BattleOrder] built in this Node
## script made Godot 4.7 report every sim script as leaked at exit.
func _confirm(orders: Array) -> void:
	var actor_id := _selected.id
	var events: Array[BattleEvent] = []
	var rejection := ""
	for order: BattleOrder in orders:
		var result := _services.processor.process(_state, order)
		if not result.is_ok():
			rejection = result.message
			break
		events.append_array(result.events)
	_mode = Mode.ANIMATING
	_highlights.clear_all()
	await _events.play(events)
	_mode = Mode.IDLE
	var actor := _state.unit(actor_id)
	if actor != null:
		_select(actor)
	else:
		deselect()
	if rejection != "":
		order_rejected.emit(rejection)


func _clear_previews() -> void:
	_preview_anchor = Reachability.NO_ANCHOR
	_attack_target_id = NO_TARGET
	_attack_plan = null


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
	_highlights.show_cells(HighlightView.LAYER_ATTACK_TARGET, _attackable_cells())
	if show_zoc:
		var zoc: Array[Vector2i] = []
		zoc.assign(ZoneOfControl.cells_for(_state, _selected.side).keys())
		_highlights.show_cells(HighlightView.LAYER_ZOC, zoc)
	if _mode == Mode.PREVIEW:
		var path := _reach.path_to(_preview_anchor)
		_highlights.show_cells(HighlightView.LAYER_PATH, _footprint_union(path, size))
		_highlights.show_cells(HighlightView.LAYER_TARGET, Footprint.cells(_preview_anchor, size))
	elif _mode == Mode.ATTACK_PREVIEW:
		var target := _state.unit(_attack_target_id)
		var marked := target.cells()
		if not _attack_plan.path.is_empty():
			_highlights.show_cells(HighlightView.LAYER_PATH, _footprint_union(_attack_plan.path, size))
			marked.append_array(Footprint.cells(_attack_plan.path.back(), size))
		_highlights.show_cells(HighlightView.LAYER_TARGET, marked)


## Cells of the enemies the selected unit can attack from where it stands.
func _attackable_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id in AttackTargeting.targets_for(_state, _selected):
		out.append_array(_state.unit(id).cells())
	return out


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
