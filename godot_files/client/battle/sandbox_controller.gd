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
## An ability's target was tapped: what it would do (AbilityService.preview).
signal ability_aiming(ability: AbilityDef)
signal ability_previewed(ability: AbilityDef, preview: AbilityPreview)

enum Mode { IDLE, SELECTED, PREVIEW, ATTACK_PREVIEW, ANIMATING, OVER, ABILITY_TARGET, ABILITY_PREVIEW }

const TAP_SLOP_PX := 10.0
const NO_TARGET := -1

var show_zoc := false:
	set(value):
		show_zoc = value
		_refresh_highlights()

## Show both alliances' deploy zones (a map-generator aid). Cells come from `deploy_cells`.
var show_deploy := false:
	set(value):
		show_deploy = value
		_refresh_highlights()
var deploy_cells: Array[Vector2i] = []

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
## The ability being aimed (ABILITY_TARGET / ABILITY_PREVIEW), its previewed target and preview.
var _ability: AbilityDef
var _ability_target: AbilityTarget
var _ability_preview: AbilityPreview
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


## The HUD's ability button: starts aiming the active actor's ability, or cancels if it is already being aimed.
func select_ability(ability_id: StringName) -> void:
	if _mode == Mode.ANIMATING or _mode == Mode.OVER or _state == null or not _state.turns.has_started():
		return
	if _ability != null and _ability.id == ability_id:
		_sync_to_turn()
		return
	var actor := _state.actor(_state.turns.active_id())
	var ability := _services.abilities.find(actor, ability_id)
	if ability == null:
		order_rejected.emit("%s has no ability '%s'" % [actor.display_name() if actor != null else "Nobody", ability_id])
		return
	_clear_previews()
	_ability = ability
	_mode = Mode.ABILITY_TARGET
	_refresh_highlights()
	ability_aiming.emit(ability)


## True while events are playing (a restart must wait for them).
func is_busy() -> bool:
	return _mode == Mode.ANIMATING


## Drops a press in progress, so its release is not a tap (a multi-finger camera gesture began).
func cancel_tap() -> void:
	_pressing = false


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
	if _ability != null:
		_on_ability_tapped(cell)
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


## What an ability aims at in this cell: the cell itself for cell targeting; for unit targeting the living unit
## there, or (when the ability allows corpses) a corpse lying there, the first that is a valid target (the
## living unit first, then corpses by id). If none is valid, the first candidate, so the rejection names it;
## null if there is nothing to aim at.
func _ability_target_at(cell: Vector2i) -> AbilityTarget:
	if _ability.targeting is CellTargeting:
		return AbilityTarget.at_cell(cell)
	var candidates: Array[int] = []
	var unit_id := _state.occupancy.unit_at(cell)
	if unit_id != OccupancyMap.EMPTY:
		candidates.append(unit_id)
	var targeting := _ability.targeting as UnitTargeting
	if targeting != null and targeting.allow_corpses:
		for corpse in _state.sorted_corpses():
			if corpse.cells().has(cell):
				candidates.append(corpse.id)
	if candidates.is_empty():
		return null
	for id in candidates:
		var target := AbilityTarget.unit(id)
		if _validate_ability(target).is_ok():
			return target
	return AbilityTarget.unit(candidates[0])


## The engine's own check of using the aimed ability on `target` (turn, costs, action, target).
func _validate_ability(target: AbilityTarget) -> OrderResult:
	return _services.engine.validate(_state, UseAbilityOrder.new(_state.turns.active_id(), _ability.id, target))


func _on_ability_tapped(cell: Vector2i) -> void:
	var target := _ability_target_at(cell)
	if target == null:
		order_rejected.emit("Tap a target for %s." % _ability.display_name)
		return
	var actor_id := _state.turns.active_id()
	if _mode == Mode.ABILITY_PREVIEW and _same_target(target, _ability_target):
		_confirm([UseAbilityOrder.new(actor_id, _ability.id, target)])
		return
	var check := _validate_ability(target)
	if not check.is_ok():
		order_rejected.emit(check.message)
		return
	var preview := _services.abilities.preview(_state, UseAbilityOrder.new(actor_id, _ability.id, target))
	_ability_target = target
	_ability_preview = preview
	_mode = Mode.ABILITY_PREVIEW
	_refresh_highlights()
	ability_previewed.emit(_ability, preview)


static func _same_target(a: AbilityTarget, b: AbilityTarget) -> bool:
	if a == null or b == null or a.is_unit() != b.is_unit():
		return false
	return a.unit_id == b.unit_id if a.is_unit() else a.cell == b.cell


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
	_ability = null
	_ability_target = null
	_ability_preview = null
	_preview_anchor = Reachability.NO_ANCHOR
	_attack_target_id = NO_TARGET
	_attack_plan = null


func _refresh_highlights() -> void:
	if _highlights == null:
		return
	_highlights.clear_all()
	if show_deploy:
		_highlights.show_cells(HighlightView.LAYER_DEPLOY, deploy_cells)
	var active := _state.unit(_state.turns.active_id()) if _state != null and _mode != Mode.OVER else null
	if active != null:
		_highlights.show_cells(HighlightView.LAYER_ACTIVE, active.cells())
	if _ability != null:
		_show_ability_highlights()
		return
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


## While aiming an ability: its valid targets (every cell for cell targeting), and the previewed area.
func _show_ability_highlights() -> void:
	var cells: Array[Vector2i] = []
	if _ability.targeting is CellTargeting:
		for y in _state.grid.height:
			for x in _state.grid.width:
				cells.append(Vector2i(x, y))
		_highlights.show_cells(HighlightView.LAYER_REACH, cells)
	else:
		var candidates: Array = _state.sorted_units().duplicate()
		candidates.append_array(_state.sorted_corpses())
		for unit: BattleUnit in candidates:
			if _validate_ability(AbilityTarget.unit(unit.id)).is_ok():
				cells.append_array(unit.cells())
		_highlights.show_cells(HighlightView.LAYER_ATTACK_TARGET, cells)
	if _mode == Mode.ABILITY_PREVIEW:
		_highlights.show_cells(HighlightView.LAYER_ABILITY_AREA, _ability_preview.area_cells)
		if not _ability_target.is_unit():
			var aimed: Array[Vector2i] = [_ability_target.cell]
			_highlights.show_cells(HighlightView.LAYER_TARGET, aimed)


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
