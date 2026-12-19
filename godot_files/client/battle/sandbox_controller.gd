class_name SandboxController
extends Node
## Hot-seat sandbox interaction (docs/design/combat-map.md §14, attacks-and-damage.md §4.4,
## turn-order-and-actions.md). The active unit, whatever its side, is selected automatically:
##   tap reachable cell -> path preview -> tap it again -> move (once per turn)
##   tap enemy -> attack preview (approach path + damage preview) -> tap it again -> move if needed, attack
##   desktop: hover an enemy (or an ability target) -> preview at the cursor -> one click -> attack (or use)
##   End turn -> the next unit in the order becomes active
## Tapping any other unit inspects it (info and footprint, no orders); tapping empty ground or the
## inspected unit again goes back to the active unit.
## Never edits sim state itself: orders go through BattleEngine and are animated from events.
## Taps come from TapDetector (InputEventMouseButton, which also covers touch via mouse emulation); hover only from
## real mouse motion with no button held (PointerKind.is_hover), so phones and camera drags never hover-preview.
## Previews and rejections carry a screen anchor for the pointer tooltip (docs/design/combat-ui.md §4).

signal selection_changed(unit: BattleUnit)
## The active actor is a commander: nothing is selected, its info is shown instead.
signal commander_active(commander: BattleCommander)
## An order or a target was refused. `message`: the developer wording (debug status). `anchor`: where to show it
## (the tap or the cursor), or NO_ANCHOR (no pointer). `tip`: the player's wording for the tooltip (RejectionText);
## "" with NO_ANCHOR, which never reaches the tooltip.
signal order_rejected(message: String, anchor: Vector2, tip: String)
## An attack is previewed. `anchor`: the cursor when `hovered`, else a point pinned above the target.
signal attack_previewed(preview: DamagePreview, attacker: BattleUnit, anchor: Vector2, hovered: bool)
## The active unit or round changed (after every played order).
signal turn_changed(state: BattleState)
signal battle_ended(outcome: BattleOutcome)
## An ability's target was tapped: what it would do (AbilityService.preview).
signal ability_aiming(ability: AbilityDef)
signal ability_previewed(ability: AbilityDef, preview: AbilityPreview, anchor: Vector2, hovered: bool)
## The attack or ability-target preview was dropped (the cursor left the target, a confirm, a cancel).
signal preview_cleared

enum Mode { IDLE, SELECTED, PREVIEW, ATTACK_PREVIEW, ANIMATING, OVER, ABILITY_TARGET, ABILITY_PREVIEW }

const NO_TARGET := -1
## A rejection without a pointer position (End turn, a missing ability): debug status only, no tooltip.
const NO_ANCHOR := Vector2(-1, -1)
## World height above a footprint's centre that a tapped preview's tooltip is pinned to (touch).
const TIP_LIFT := 1.4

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
## True while the attack / ability-target preview shown came from hover (the cursor leaving drops it).
var _hover_preview := false
## What the cursor was last over (a unit, a cell or nothing), so hover reacts only when that changes.
var _hover_key := ""
var _taps := TapDetector.new()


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
		order_rejected.emit("%s has no ability '%s'" % [actor.display_name() if actor != null else "Nobody", ability_id],
				NO_ANCHOR, "")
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
	_taps.cancel()


## Goes back to the active unit (drops previews and inspection).
func deselect() -> void:
	if _mode == Mode.ANIMATING:
		return
	_sync_to_turn()


func _unhandled_input(event: InputEvent) -> void:
	if _taps.feed(event):
		get_viewport().set_input_as_handled()
		_on_tap(_taps.tap_position)
	elif PointerKind.is_hover(event):
		hover((event as InputEventMouseMotion).position)  # not handled: the camera inputs see it too


## Desktop hover at `screen_position`: over an attackable enemy (or a valid ability target while aiming) previews it
## at the cursor, over one that can't be targeted shows the reason there, elsewhere drops a hover preview. Ignored
## while animating, after the battle, when not commanding, and while a tapped preview is shown.
func hover(screen_position: Vector2) -> void:
	if _state == null or _mode == Mode.ANIMATING or _mode == Mode.OVER or not _state.turns.has_started():
		return
	var aiming := _ability != null
	if aiming:
		if _mode == Mode.ABILITY_PREVIEW and not _hover_preview:
			return
	elif not (_mode == Mode.SELECTED or (_mode == Mode.ATTACK_PREVIEW and _hover_preview)) \
			or not _is_commanding() or not _state.turns.can_act():
		return
	var cell := CellPicker.pick(_camera, screen_position, _state.grid)
	var target: AbilityTarget = null
	var enemy: BattleUnit = null
	var key := ""
	if cell != CellPicker.NO_CELL:
		if aiming:
			target = _ability_target_at(cell)
			key = _target_key(target)
		else:
			var unit := _state.unit(_state.occupancy.unit_at(cell))
			if unit != null and _state.relations.is_hostile(_selected.side, unit.side):
				enemy = unit
				key = "u%d" % unit.id
	if key == _hover_key:
		return
	_drop_hover_preview()
	if target != null:
		_preview_ability(target, screen_position, true, screen_position)
	elif enemy != null:
		_preview_attack(enemy, screen_position, true, screen_position)
	_hover_key = key  # after the preview, which starts from a clean slate


## Drops a preview that came from hover: back to SELECTED (or to aiming), and tells the HUD.
func _drop_hover_preview() -> void:
	if not _hover_preview:
		return
	_hover_preview = false
	if _ability != null:
		_ability_target = null
		_ability_preview = null
		_mode = Mode.ABILITY_TARGET
	else:
		_attack_target_id = NO_TARGET
		_attack_plan = null
		_mode = Mode.SELECTED
	_refresh_highlights()
	preview_cleared.emit()


static func _target_key(target: AbilityTarget) -> String:
	if target == null:
		return ""
	return "u%d" % target.unit_id if target.is_unit() else "c%d,%d" % [target.cell.x, target.cell.y]


func _on_tap(screen_position: Vector2) -> void:
	if _mode == Mode.ANIMATING or _state == null:
		return
	var cell := CellPicker.pick(_camera, screen_position, _state.grid)
	if cell == CellPicker.NO_CELL:
		_sync_to_turn()
		return
	if _ability != null:
		_on_ability_tapped(cell, screen_position)
		return
	var unit_id := _state.occupancy.unit_at(cell)
	if unit_id != OccupancyMap.EMPTY:
		_on_unit_tapped(_state.unit(unit_id), screen_position)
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


func _on_ability_tapped(cell: Vector2i, screen_position: Vector2) -> void:
	var target := _ability_target_at(cell)
	if target == null:
		var hint := "Tap a target for %s." % _ability.display_name
		order_rejected.emit(hint, screen_position, hint)
		return
	if _mode == Mode.ABILITY_PREVIEW and _same_target(target, _ability_target):
		_confirm([UseAbilityOrder.new(_state.turns.active_id(), _ability.id, target)])
		return
	_preview_ability(target, _pinned_anchor_for(target), false, screen_position)


## Previews the aimed ability on `target` (tap or hover). An invalid target is rejected at `reject_at` (the pointer)
## and changes nothing. `anchor` is where the HUD shows the preview.
func _preview_ability(target: AbilityTarget, anchor: Vector2, hovered: bool, reject_at: Vector2) -> void:
	var check := _validate_ability(target)
	if not check.is_ok():
		order_rejected.emit(check.message, reject_at, RejectionText.for_result(check))
		return
	var actor_id := _state.turns.active_id()
	var preview := _services.abilities.preview(_state, UseAbilityOrder.new(actor_id, _ability.id, target))
	_ability_target = target
	_ability_preview = preview
	_hover_preview = hovered
	_mode = Mode.ABILITY_PREVIEW
	_refresh_highlights()
	ability_previewed.emit(_ability, preview, anchor, hovered)


## Where a tapped preview's tooltip is pinned: above the aimed unit's (or corpse's) footprint, or the aimed cell.
func _pinned_anchor_for(target: AbilityTarget) -> Vector2:
	if not target.is_unit():
		return _pinned_anchor(target.cell, 1)
	var unit := _state.unit(target.unit_id)
	if unit == null:
		unit = _state.corpse(target.unit_id)
	return _pinned_anchor(unit.anchor, unit.size()) if unit != null else NO_ANCHOR


## The screen point TIP_LIFT above the centre of a size x size footprint at `anchor`.
func _pinned_anchor(anchor: Vector2i, size: int) -> Vector2:
	return _camera.unproject_position(BoardCoords.footprint_center(anchor, size) + Vector3.UP * TIP_LIFT)


static func _same_target(a: AbilityTarget, b: AbilityTarget) -> bool:
	if a == null or b == null or a.is_unit() != b.is_unit():
		return false
	return a.unit_id == b.unit_id if a.is_unit() else a.cell == b.cell


func _on_unit_tapped(tapped: BattleUnit, screen_position: Vector2) -> void:
	if _is_commanding() and _state.turns.can_act() \
			and _state.relations.is_hostile(_selected.side, tapped.side):
		_on_enemy_tapped(tapped, screen_position)
	elif tapped == _selected:
		_sync_to_turn()
	else:
		_select(tapped)


## True if the shown unit is the active unit and the battle is running: its orders can be given.
func _is_commanding() -> bool:
	return _mode != Mode.OVER and _selected != null and _state.turns.is_active(_selected.id)


## Selects unit `unit_id` as tapping it on the board would (the turn feed's icons): its info and selection; the
## active unit gets its orders back. Ignored while events play and for an id that is not a living unit.
func inspect(unit_id: int) -> void:
	if _state == null or _mode == Mode.ANIMATING:
		return
	var unit := _state.unit(unit_id)
	if unit != null:
		_select(unit)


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


func _on_enemy_tapped(target: BattleUnit, screen_position: Vector2) -> void:
	if _mode == Mode.ATTACK_PREVIEW and target.id == _attack_target_id:
		_confirm([_attack_plan.order(_selected.id, target.id)])  # one order: move (if needed) + attack
		return
	_preview_attack(target, _pinned_anchor(target.anchor, target.size()), false, screen_position)


## Previews an attack on `target` (tap or hover): the approach path and the damage preview. An enemy it can't
## attack is rejected at `reject_at` (the pointer) and changes nothing. `anchor` is where the HUD shows the preview.
func _preview_attack(target: BattleUnit, anchor: Vector2, hovered: bool, reject_at: Vector2) -> void:
	var may_move := _state.turns.can_move()
	var plan := AttackPlanner.plan(_state, _services.pathfinder, _selected, target, may_move)
	if not plan.ok:
		order_rejected.emit(plan.message, reject_at, RejectionText.for_attack_plan(plan, may_move))
		return
	_clear_previews()
	_attack_plan = plan
	_attack_target_id = target.id
	_hover_preview = hovered
	_mode = Mode.ATTACK_PREVIEW
	_refresh_highlights()
	var request := DamageRequest.for_attack(_selected, target, BasicAttack.profile_for(_selected), plan.anchor)
	attack_previewed.emit(_services.damage.preview(_state, request), _selected, anchor, hovered)


## Submits the orders (OrderRunner: in sequence, stopping at the first rejection), plays every resulting event,
## then follows the turn to whichever unit is active. An interruption is reported like a rejection.
## `orders` is an untyped Array of BattleOrder on purpose: a typed Array[BattleOrder] built in this Node
## script made Godot 4.7 report every sim script as leaked at exit.
func _confirm(orders: Array) -> void:
	var outcome := OrderRunner.submit_all(_services.engine, _state, orders)
	_mode = Mode.ANIMATING
	_hover_preview = false
	_hover_key = ""
	_highlights.clear_all()
	preview_cleared.emit()
	await _events.play(outcome.events)
	_mode = Mode.IDLE
	_after_play()
	if outcome.rejection != "":
		order_rejected.emit(outcome.rejection, NO_ANCHOR, "")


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


## Drops every preview and aim. Tells the HUD when an attack or ability-target preview was shown.
func _clear_previews() -> void:
	var had_preview := _attack_target_id != NO_TARGET or _ability_target != null
	_hover_preview = false
	_hover_key = ""
	_ability = null
	_ability_target = null
	_ability_preview = null
	_preview_anchor = Reachability.NO_ANCHOR
	_attack_target_id = NO_TARGET
	_attack_plan = null
	if had_preview:
		preview_cleared.emit()


func _refresh_highlights() -> void:
	if _highlights == null:
		return
	_highlights.clear_all()
	if show_deploy:
		_highlights.show_cells(HighlightView.LAYER_DEPLOY, deploy_cells)
	var active := _state.unit(_state.turns.active_id()) if _state != null and _mode != Mode.OVER else null
	if active != null:
		_highlights.show_footprints(HighlightView.LAYER_ACTIVE, [_footprint(active)] as Array[Rect2i])
	if _ability != null:
		_show_ability_highlights()
		return
	if _selected == null:
		return
	var size := _selected.size()
	if _reach != null:
		var stop_cells := Footprint.union(_reach.stoppable_anchors(), size)
		var pass_anchors: Array[Vector2i] = []
		for anchor in _reach.reachable_anchors():
			if not _reach.can_stop_at(anchor):
				pass_anchors.append(anchor)
		_highlights.show_cells(HighlightView.LAYER_REACH, stop_cells)
		_highlights.show_cells(HighlightView.LAYER_PASS_ONLY, Footprint.union(pass_anchors, size, stop_cells))
	_highlights.show_footprints(HighlightView.LAYER_SELECTION, [_footprint(_selected)] as Array[Rect2i])
	if _is_commanding() and _state.turns.can_act():
		_highlights.show_footprints(HighlightView.LAYER_ATTACK_TARGET, _attackable_footprints())
	if show_zoc:
		var zoc: Array[Vector2i] = []
		zoc.assign(ZoneOfControl.cells_for(_state, _selected.side).keys())
		_highlights.show_cells(HighlightView.LAYER_ZOC, zoc)
	if _mode == Mode.PREVIEW:
		var path := _reach.path_to(_preview_anchor)
		_highlights.show_cells(HighlightView.LAYER_PATH, Footprint.union(path, size))
		_highlights.show_cells(HighlightView.LAYER_DESTINATION, Footprint.cells(_preview_anchor, size))
	elif _mode == Mode.ATTACK_PREVIEW:
		var target := _state.unit(_attack_target_id)
		_highlights.show_footprints(HighlightView.LAYER_TARGET, [_footprint(target)] as Array[Rect2i])
		if not _attack_plan.path.is_empty():
			_highlights.show_cells(HighlightView.LAYER_PATH, Footprint.union(_attack_plan.path, size))
			_highlights.show_cells(HighlightView.LAYER_DESTINATION, Footprint.cells(_attack_plan.path.back(), size))


## While aiming an ability: where it can be aimed (every cell for cell targeting; the valid target units
## otherwise), and the previewed area with the aimed unit or cell.
func _show_ability_highlights() -> void:
	if _ability.targeting is CellTargeting:
		var cells: Array[Vector2i] = []
		for y in _state.grid.height:
			for x in _state.grid.width:
				cells.append(Vector2i(x, y))
		_highlights.show_cells(HighlightView.LAYER_ABILITY_RANGE, cells)
	else:
		# Corpses first: a living unit standing on a corpse writes its own footprint key last.
		var candidates: Array = _state.sorted_corpses().duplicate()
		candidates.append_array(_state.sorted_units())
		var rects: Array[Rect2i] = []
		for unit: BattleUnit in candidates:
			if _validate_ability(AbilityTarget.unit(unit.id)).is_ok():
				rects.append(_footprint(unit))
		_highlights.show_footprints(HighlightView.LAYER_ATTACK_TARGET, rects)
	if _mode != Mode.ABILITY_PREVIEW:
		return
	_highlights.show_cells(HighlightView.LAYER_ABILITY_AREA, _ability_preview.area_cells)
	if not _ability_target.is_unit():
		_highlights.show_cells(HighlightView.LAYER_DESTINATION, [_ability_target.cell] as Array[Vector2i])
		return
	var aimed := _state.unit(_ability_target.unit_id)
	if aimed != null:
		_highlights.show_footprints(HighlightView.LAYER_TARGET, [_footprint(aimed)] as Array[Rect2i])
	else:  # a corpse: a living unit may stand on it, so mark its cells, not a footprint of its own
		var corpse := _state.corpse(_ability_target.unit_id)
		if corpse != null:
			_highlights.show_cells(HighlightView.LAYER_DESTINATION, corpse.cells())


## Footprints of the enemies the selected unit can attack from where it stands, one per enemy.
func _attackable_footprints() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for id in AttackTargeting.targets_for(_state, _selected):
		out.append(_footprint(_state.unit(id)))
	return out


static func _footprint(unit: BattleUnit) -> Rect2i:
	return HighlightGrid.footprint_rect(unit.anchor, unit.size())
