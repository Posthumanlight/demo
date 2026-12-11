class_name SandboxController
extends Node
## Hot-seat sandbox interaction (docs/design/combat-map.md §14, attacks-and-damage.md §4.4,
## turn-order-and-actions.md). The active unit, whatever its side, is selected automatically:
##   tap reachable cell -> path preview -> tap it again -> move (once per turn)
##   tap enemy -> attack preview (approach path + damage preview) -> tap it again -> move if needed, attack
##   End turn -> the next unit in the order becomes active
## Tapping any other unit inspects it (info and footprint, no orders); tapping empty ground or the
## inspected unit again goes back to the active unit.
## Never edits sim state itself: orders go through BattleEngine and are animated from events.
## Taps come from InputEventMouseButton, which also covers touch via mouse emulation.

signal selection_changed(unit: BattleUnit)
## The active actor is a commander: nothing is selected, its info is shown instead.
signal commander_active(commander: BattleCommander)
signal order_rejected(message: String)
signal attack_previewed(preview: DamagePreview, attacker: BattleUnit)
## The active unit or round changed (after every played order).
signal turn_changed(state: BattleState)
signal battle_ended(outcome: BattleOutcome)

enum Mode { IDLE, SELECTED, PREVIEW, ATTACK_PREVIEW, ANIMATING, OVER }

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
## The unit shown: the active unit, or another unit being inspected.
var _selected: BattleUnit
## Reachable positions of the active unit; null when it can't move (or while inspecting).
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


## Plays the battle's opening (round 1) and selects the first active unit.
func start_battle() -> void:
	_mode = Mode.ANIMATING
	await _events.play(_services.engine.start_battle(_state))
	_mode = Mode.IDLE
	_after_play()


## Ends the active unit's turn (the HUD's End turn button).
func end_turn() -> void:
	if _mode == Mode.ANIMATING or _mode == Mode.OVER or _state == null:
		return
	_confirm([EndTurnOrder.new(_state.turns.active_id())])


## Goes back to the active unit (drops previews and inspection).
func deselect() -> void:
	if _mode == Mode.ANIMATING:
		return
	_sync_to_turn()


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


func _on_tap(screen_position: Vector2) -> void:
	if _mode == Mode.ANIMATING or _state == null:
		return
	var cell := CellPicker.pick(_camera, screen_position, _state.grid)
	if cell == CellPicker.NO_CELL:
		_sync_to_turn()
		return
	var unit_id := _state.occupancy.unit_at(cell)
	if unit_id != OccupancyMap.EMPTY:
		_on_unit_tapped(_state.unit(unit_id))
		return
	if _is_commanding() and _reach != null:
		var anchor := _reach.best_stop_covering(cell)
		if anchor != Reachability.NO_ANCHOR:
			if _mode == Mode.PREVIEW and anchor == _preview_anchor:
				_confirm([MoveOrder.new(_selected.id, _reach.path_to(_preview_anchor))])
			else:
				_preview_move(anchor)
			return
	_sync_to_turn()


func _on_unit_tapped(tapped: BattleUnit) -> void:
	if _is_commanding() and _state.turns.can_act() \
			and _state.relations.is_hostile(_selected.side, tapped.side):
		_on_enemy_tapped(tapped)
	elif tapped == _selected:
		_sync_to_turn()
	else:
		_select(tapped)


## True if the shown unit is the active unit and the battle is running: its orders can be given.
func _is_commanding() -> bool:
	return _mode != Mode.OVER and _selected != null and _state.turns.is_active(_selected.id)


func _select(unit: BattleUnit) -> void:
	_selected = unit
	_reach = null
	if _is_commanding() and _state.turns.can_move():
		_reach = _services.pathfinder.reachable(_state, unit)
	_clear_previews()
	if _mode != Mode.OVER:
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
		_confirm([_attack_plan.order(_selected.id, target.id)])  # one order: move (if needed) + attack
		return
	var plan := AttackPlanner.plan(_state, _services.pathfinder, _selected, target, _state.turns.can_move())
	if not plan.ok:
		order_rejected.emit(plan.message)
		return
	_clear_previews()
	_attack_plan = plan
	_attack_target_id = target.id
	_mode = Mode.ATTACK_PREVIEW
	_refresh_highlights()
	var request := DamageRequest.for_attack(_selected, target, BasicAttack.profile_for(_selected), plan.anchor)
	attack_previewed.emit(_services.damage.preview(_state, request), _selected)


## Submits the orders through the engine in sequence (stopping at the first rejection), plays every
## resulting event, then follows the turn to whichever unit is active. An order interrupted on the way
## (order_interrupted, e.g. the attacker died on its path) is reported like a rejection.
## `orders` is an untyped Array of BattleOrder on purpose: a typed Array[BattleOrder] built in this Node
## script made Godot 4.7 report every sim script as leaked at exit.
func _confirm(orders: Array) -> void:
	var events: Array[BattleEvent] = []
	var rejection := ""
	for order: BattleOrder in orders:
		var result := _services.engine.submit(_state, order)
		if not result.is_ok():
			rejection = result.message
			break
		events.append_array(result.events)
		for e in result.events:
			var interrupted := e as OrderInterruptedEvent
			if interrupted != null:
				rejection = "%s interrupted: %s" % [String(interrupted.stage_type).capitalize(), interrupted.reason]
	_mode = Mode.ANIMATING
	_highlights.clear_all()
	await _events.play(events)
	_mode = Mode.IDLE
	_after_play()
	if rejection != "":
		order_rejected.emit(rejection)


func _after_play() -> void:
	if _state.is_over():
		_mode = Mode.OVER
		_selected = null
		_reach = null
		_clear_previews()
		_refresh_highlights()
		selection_changed.emit(null)
		turn_changed.emit(_state)
		battle_ended.emit(_state.outcome)
		return
	_sync_to_turn()


## Shows the active unit with its orders available.
func _sync_to_turn() -> void:
	if _mode == Mode.OVER or not _state.turns.has_started():
		return
	var actor := _state.actor(_state.turns.active_id())
	if actor == null:
		return
	var commander := actor as BattleCommander
	if commander != null:
		_show_commander_turn(commander)
	else:
		_select(actor as BattleUnit)
	turn_changed.emit(_state)


## A commander acts without a board position: no selection or highlights, taps only inspect.
func _show_commander_turn(commander: BattleCommander) -> void:
	_selected = null
	_reach = null
	_clear_previews()
	_mode = Mode.SELECTED
	_refresh_highlights()
	selection_changed.emit(null)
	commander_active.emit(commander)


func _clear_previews() -> void:
	_preview_anchor = Reachability.NO_ANCHOR
	_attack_target_id = NO_TARGET
	_attack_plan = null


func _refresh_highlights() -> void:
	if _highlights == null:
		return
	_highlights.clear_all()
	var active := _state.unit(_state.turns.active_id()) if _state != null and _mode != Mode.OVER else null
	if active != null:
		_highlights.show_cells(HighlightView.LAYER_ACTIVE, active.cells())
	if _selected == null:
		return
	var size := _selected.size()
	if _reach != null:
		var stop_cells := _footprint_union(_reach.stoppable_anchors(), size)
		var pass_anchors: Array[Vector2i] = []
		for anchor in _reach.reachable_anchors():
			if not _reach.can_stop_at(anchor):
				pass_anchors.append(anchor)
		_highlights.show_cells(HighlightView.LAYER_REACH, stop_cells)
		_highlights.show_cells(HighlightView.LAYER_PASS_ONLY, _footprint_union(pass_anchors, size, stop_cells))
	_highlights.show_cells(HighlightView.LAYER_SELECTION, _selected.cells())
	if _is_commanding() and _state.turns.can_act():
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
