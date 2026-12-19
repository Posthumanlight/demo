class_name DeploymentController
extends Node
## Turn-0 interaction (docs/design/deployment.md), the sibling of SandboxController for the deployment phase:
##   tap a unit of the deploying side -> it is selected, its legal cells are highlighted
##   tap a cell -> the unit is redeployed there (DeploymentRules.anchor_covering picks the anchor)
##   Ready (confirm_side) -> the next side deploys, or the battle starts and `finished` is emitted
## Tapping a unit of another side selects it too (the demo's Remove acts on it) but it can't be moved. Never edits sim state itself: orders go through BattleEngine
## (OrderRunner) and are animated from events.

signal selection_changed(unit: BattleUnit)
## A new side deploys now (also for the first side, once the phase has opened).
signal side_changed(side: int)
## Something was refused, as SandboxController.order_rejected: the developer `message` (debug status), the tap
## `anchor` or NO_ANCHOR (no pointer: Ready, WAIT_MESSAGE), and the player's `tip` ("" with NO_ANCHOR).
signal order_rejected(message: String, anchor: Vector2, tip: String)
## The last side was Ready and the battle-start events have played: round 1 is running.
signal finished

const NO_UNIT := -1
## A rejection without a pointer position (the same value as SandboxController's).
const NO_ANCHOR := SandboxController.NO_ANCHOR
## After the deploying side changes, input waits this long, so a double tap on Ready can't skip the next side's
## deployment (hot-seat: the device is handed over).
const HANDOVER_SECONDS := 0.4
## Shown when Ready is pressed while events play or during the handover pause.
const WAIT_MESSAGE := "Wait a moment, then press Ready again."

var _state: BattleState
var _services: BattleServices
var _events: BattleEventPlayer
var _highlights: HighlightView
var _camera: Camera3D
var _taps := TapDetector.new()
var _busy := false
## The tapped unit, any side (only one of the deploying side can be moved), or NO_UNIT.
var _selected_id := NO_UNIT
var _shown_side := 0


func setup(state: BattleState, services: BattleServices, events: BattleEventPlayer,
		highlights: HighlightView, camera: Camera3D) -> void:
	_state = state
	_services = services
	_events = events
	_highlights = highlights
	_camera = camera


## Opens the battle: plays the opening (turn 0 for the first side).
func open() -> void:
	_busy = true
	await _events.play(_services.engine.start_battle(_state))
	_busy = false
	_after_play()


## Ready for the deploying side (the HUD's Ready button). Ignored, with WAIT_MESSAGE, while events play.
func confirm_side() -> void:
	if _busy:
		order_rejected.emit(WAIT_MESSAGE, NO_ANCHOR, "")
		return
	if _state == null or not _state.deployment.is_open():
		return
	await _run([ConfirmDeploymentOrder.new(_state.deployment.current_side())])


## True while events are playing (Ready, a restart or an army edit must wait).
func is_busy() -> bool:
	return _busy


func selected_unit_id() -> int:
	return _selected_id


## Drops a press in progress, so its release is not a tap (a multi-finger camera gesture began).
func cancel_tap() -> void:
	_taps.cancel()


func _unhandled_input(event: InputEvent) -> void:
	if _taps.feed(event):
		get_viewport().set_input_as_handled()
		_on_tap(_taps.tap_position)


func _on_tap(screen_position: Vector2) -> void:
	if _busy or _state == null or not _state.deployment.is_open():
		return
	var cell := CellPicker.pick(_camera, screen_position, _state.grid)
	if cell == CellPicker.NO_CELL:
		_select(null)
		return
	var unit_id := _state.occupancy.unit_at(cell)
	if unit_id != OccupancyMap.EMPTY:
		_select(_state.unit(unit_id))
		return
	var selected := _movable()
	if selected == null:
		return
	var anchor := DeploymentRules.anchor_covering(_state, selected, cell)
	if anchor == Reachability.NO_ANCHOR:
		order_rejected.emit("%s can't stand there: tap a highlighted cell." % selected.display_name(), screen_position,
				RejectionText.CANT_DEPLOY)
		return
	await _run([RedeployOrder.new(selected.id, anchor)])


## Selects a unit (movable if it belongs to the deploying side); null clears the selection.
func _select(unit: BattleUnit) -> void:
	_selected_id = unit.id if unit != null else NO_UNIT
	_refresh_highlights()
	selection_changed.emit(unit)


## The selected unit if the deploying side may move it, else null.
func _movable() -> BattleUnit:
	var unit := _state.unit(_selected_id)
	return unit if unit != null and unit.side == _state.deployment.current_side() else null


## `orders` is an untyped Array of BattleOrder (typed arrays of sim classes in Node scripts leak in Godot 4.7).
func _run(orders: Array) -> void:
	_busy = true
	var side_before := _state.deployment.current_side()
	var outcome := OrderRunner.submit_all(_services.engine, _state, orders)
	await _events.play(outcome.events)
	if _state.deployment.is_open() and _state.deployment.current_side() != side_before:
		await get_tree().create_timer(HANDOVER_SECONDS).timeout
	_busy = false
	if outcome.rejection != "":
		order_rejected.emit(outcome.rejection, NO_ANCHOR, "")
	_after_play()


func _after_play() -> void:
	if not _state.deployment.is_open():
		_selected_id = NO_UNIT
		_highlights.clear_all()
		finished.emit()
		return
	var side := _state.deployment.current_side()
	if side != _shown_side:
		_shown_side = side
		_selected_id = NO_UNIT
		selection_changed.emit(null)
		side_changed.emit(side)
	_refresh_highlights()


## The deploying side's zone, the selected unit's footprint and, if it is movable, the cells it can move to.
func _refresh_highlights() -> void:
	_highlights.clear_all()
	var zone := _state.deployment.zone_for(_state.deployment.current_side())
	if zone != null:
		_highlights.show_cells(HighlightView.LAYER_DEPLOY, zone.cells)
	var inspected := _state.unit(_selected_id)
	if inspected != null:
		_highlights.show_footprints(HighlightView.LAYER_SELECTION,
				[HighlightGrid.footprint_rect(inspected.anchor, inspected.size())] as Array[Rect2i])
	var selected := _movable()
	if selected == null:
		return
	var anchors := DeploymentRules.legal_anchors(_state, selected.side, selected.size(), selected.id)
	_highlights.show_cells(HighlightView.LAYER_REACH, Footprint.union(anchors, selected.size()))
