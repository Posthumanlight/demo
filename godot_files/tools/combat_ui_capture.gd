extends SceneTree
## Screenshots of fixed battle-UI states, for checking the combat UI's look (docs/design/combat-ui.md). Windowed:
##   godot --path godot_files -s res://tools/combat_ui_capture.gd -- --states=selection --capture=<dir> [--window=WxH]
##       [--ui=<percent>]
## (From PowerShell 5.1, which drops a bare `--`, stop its parsing first: `& $g --% --path godot_files -s ... -- ...`.)
## `--window` sets the window size first (e.g. 1280x720; 1560x720 is a 19.5:9 phone in landscape at the same scaled
## size as 2340x1080); `--ui` the UI size (75 to 150, limited to what fits the window, as in the game's options; the
## player's own choice never counts here). Opens the battle sandbox, waits for the opening to play, then puts it in each state and saves
## `<dir>/<state>.png`. States, in the order given (they share one battle):
##   selection       the opening: the active unit selected, its reach shown
##   move_preview    the active unit's move previewed: path + destination
##   attack_targets  turns played until the active unit can attack an enemy from where it stands
##   hover_attack    as attack_targets, then the mouse hovers the first attackable enemy: the preview tooltip at the
##                   cursor, the target outlined (pulsing)
##   inspect         another unit of the active side tapped: selection (blue) and active (gold) apart
##   zoc             the enemy ZoC overlay switched on (stays on for later states)
##   debug_hidden    the Debug toggle switched off: only the real combat UI is left (stays off for later states)
##   feed_collapsed  the turn feed collapsed: the active actor and the next one
##   feed_expanded   the turn feed expanded: the rest of the round (scrolls when it does not fit)
##   feed_ping       the turn feed collapsed, then the first unit icon that is not the active actor tapped: that unit
##                   pinged (pulsing outline) and selected, its info in the unit panel
##   forest_labels   a new small battle (replaces the demo one) with a band of forest: the active unit, an enemy and
##                   site A stand in front of it, an enemy inside it and one behind it. Their labels sit over the
##                   forest blocks and the reach highlight runs under them (RenderOrder: the forest tints the
##                   highlights, never the labels). Built with the tests' BattleBuilder (both are dev-only).
## The battle is driven through the controller (moves, End turn, taps; some private hooks, it is a dev tool); game
## data is untouched.

const SANDBOX_SCENE := "res://client/battle/battle_sandbox.tscn"
## Upper bound on waiting for the opening's animations.
const OPENING_TIMEOUT_SECONDS := 15.0
## Frames to let a state settle (camera easing, texture upload) before the shot.
const SETTLE_SECONDS := 0.6
## At most this many orders (moves or End turn) are played looking for a unit with an attack.
const MAX_TURNS_ENDED := 40

var _sandbox: BattleSandbox


func _initialize() -> void:
	var args := _args()
	if not args.has("capture"):
		printerr("usage: -- --capture=<dir> [--states=selection,...]")
		quit(1)
		return
	var states := String(args.get("states", "selection")).split(",", false)
	for state in states:
		if not _preparers().has(state):
			printerr("unknown state '%s' (have: %s)" % [state, ", ".join(_preparers().keys())])
			quit(1)
			return
	var window := Vector2i.ZERO
	if args.has("window"):
		var parts := String(args["window"]).split("x")
		window = Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 2 else Vector2i.ZERO
		if window.x <= 0 or window.y <= 0:
			printerr("bad --window '%s' (want WxH, e.g. 1280x720)" % args["window"])
			quit(1)
			return
	_run(String(args["capture"]), states, window)


func _run(dir: String, states: PackedStringArray, window: Vector2i) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	if window != Vector2i.ZERO:
		DisplayServer.window_set_size(window)
		await process_frame
		await process_frame
		print("window ", DisplayServer.window_get_size(), ", viewport ", root.get_visible_rect().size)
	if _args().has("ui"):
		root.content_scale_factor = UiScale.factor(int(_args()["ui"]), root.size, root.content_scale_size, 0, false)
	_sandbox = load(SANDBOX_SCENE).instantiate()
	root.add_child(_sandbox)
	await _wait_for_opening()
	for state in states:
		await (_preparers()[state] as Callable).call()
		await create_timer(SETTLE_SECONDS).timeout
		await RenderingServer.frame_post_draw
		var path := dir.path_join("%s.png" % state)
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
	quit()


## State name -> coroutine that puts the sandbox in that state.
func _preparers() -> Dictionary:
	return {
		"selection": _prepare_selection,
		"move_preview": _prepare_move_preview,
		"attack_targets": _prepare_attack_targets,
		"hover_attack": _prepare_hover_attack,
		"inspect": _prepare_inspect,
		"zoc": _prepare_zoc,
		"debug_hidden": _prepare_debug_hidden,
		"feed_collapsed": _prepare_feed_collapsed,
		"feed_expanded": _prepare_feed_expanded,
		"feed_ping": _prepare_feed_ping,
		"forest_labels": _prepare_forest_labels,
	}


## The opening already selects the active unit and shows its reach.
func _prepare_selection() -> void:
	await process_frame


## Previews a move of the active unit to the stoppable anchor farthest from it (ties: the first in sorted order).
func _prepare_move_preview() -> void:
	var controller := _controller()
	controller.deselect()
	var unit := _sandbox.state.unit(_sandbox.state.turns.active_id())
	var reach := controller._reach
	if unit == null or reach == null:
		printerr("move_preview: the active actor can't move")
		return
	var best := Reachability.NO_ANCHOR
	for anchor in reach.stoppable_anchors():
		if anchor != unit.anchor and (best == Reachability.NO_ANCHOR or reach.cost_to(anchor) > reach.cost_to(best)):
			best = anchor
	controller._preview_move(best)
	await process_frame


## Plays turns (move towards the nearest enemy, else End turn) until the active unit has an enemy to attack from
## where it stands.
func _prepare_attack_targets() -> void:
	var controller := _controller()
	controller.deselect()
	for i in MAX_TURNS_ENDED:
		var state := _sandbox.state
		var unit := state.unit(state.turns.active_id())
		if unit != null and not AttackTargeting.targets_for(state, unit).is_empty():
			return
		var reach := controller._reach
		if unit != null and reach != null and state.turns.can_move():
			var anchor := _closest_to_an_enemy(state, unit, reach)
			if anchor != unit.anchor:
				controller._confirm([MoveOrder.new(unit.id, reach.path_to(anchor))])
				await process_frame
				await _wait_while_busy()
				continue
		controller.end_turn()
		await process_frame
		await _wait_while_busy()
	printerr("attack_targets: no unit with a target within %d turns" % MAX_TURNS_ENDED)


## Reaches a unit with a target (attack_targets), then moves a real (non-emulated) mouse over the first one through
## the viewport, as a desktop player hovering it would.
func _prepare_hover_attack() -> void:
	await _prepare_attack_targets()
	var state := _sandbox.state
	var unit := state.unit(state.turns.active_id())
	if unit == null:
		printerr("hover_attack: a commander is active")
		return
	var targets := AttackTargeting.targets_for(state, unit)
	if targets.is_empty():
		printerr("hover_attack: the active unit has no target")
		return
	var target := state.unit(targets[0])
	var camera := _sandbox.get_node("Camera3D") as Camera3D
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position(BoardCoords.footprint_center(target.anchor, target.size()))
	motion.global_position = motion.position
	_sandbox.get_viewport().push_input(motion)
	await process_frame


## The stoppable anchor (or the unit's own) nearest to any living enemy.
func _closest_to_an_enemy(state: BattleState, unit: BattleUnit, reach: Reachability) -> Vector2i:
	var best := unit.anchor
	var best_distance := _enemy_distance(state, unit, unit.anchor)
	for anchor in reach.stoppable_anchors():
		var distance := _enemy_distance(state, unit, anchor)
		if distance < best_distance:
			best = anchor
			best_distance = distance
	return best


func _enemy_distance(state: BattleState, unit: BattleUnit, anchor: Vector2i) -> int:
	var nearest := 1 << 30
	for other in state.sorted_units():
		if state.relations.is_hostile(unit.side, other.side):
			nearest = mini(nearest, Footprint.distance(anchor, unit.size(), other.anchor, other.size()))
	return nearest


## Taps the active side's unit nearest to the active unit (ties: the lower id), as a player inspecting it would.
func _prepare_inspect() -> void:
	var controller := _controller()
	controller.deselect()
	var state := _sandbox.state
	var active := state.unit(state.turns.active_id())
	if active == null:
		printerr("inspect: a commander is active")
		return
	var nearest: BattleUnit = null
	for unit in state.sorted_units():
		if unit == active or unit.side != active.side:
			continue
		if nearest == null or Footprint.distance(active.anchor, active.size(), unit.anchor, unit.size()) 				< Footprint.distance(active.anchor, active.size(), nearest.anchor, nearest.size()):
			nearest = unit
	if nearest == null:
		printerr("inspect: the active unit has no ally")
		return
	var camera := _sandbox.get_node("Camera3D") as Camera3D
	controller._on_tap(camera.unproject_position(BoardCoords.cell_center(nearest.anchor)))
	await process_frame


func _prepare_zoc() -> void:
	var controller := _controller()
	controller.deselect()
	controller.show_zoc = true
	await process_frame


func _prepare_debug_hidden() -> void:
	_hud().set_debug_shown(false)
	await process_frame


func _prepare_feed_collapsed() -> void:
	_controller().deselect()
	_hud().turn_feed.set_expanded(false)
	await process_frame


func _prepare_feed_expanded() -> void:
	_controller().deselect()
	_hud().turn_feed.set_expanded(true)
	await process_frame


## Taps the first icon of a unit that is not the active actor, as a player would (collapsed if it shows there).
func _prepare_feed_ping() -> void:
	var feed := _hud().turn_feed
	_controller().deselect()
	feed.set_expanded(false)
	var icon := _inactive_unit_icon(feed)
	if icon == null:
		feed.set_expanded(true)
		icon = _inactive_unit_icon(feed)
	if icon == null:
		printerr("feed_ping: no unit icon besides the active actor")
		return
	icon.pressed.emit()
	await process_frame


##   0 1 2 3 4 5 6 7 8 9
## 0 . . . . E . . . . .     U  the active unit (side 1), in front of the forest; its reach runs under the forest
## 1 . . ^ ^ ^ ^ ^ ^ . .     E  enemies: one behind the forest, one inside it, one in front of it
## 2 . . ^ ^ ^ ^ E ^ . .     A  site A, in front of the forest
## 3 . . . U . E . A . .
## 4 . . . . . . . . . .
func _prepare_forest_labels() -> void:
	var scenario := BattleBuilder.new().map([
		"..........",
		"..^^^^^^..",
		"..^^^^^^..",
		"..........",
		"..........",
	]).unit(1, Vector2i(3, 3)).with_stats({StatIds.SPEED: 9}).count(10) 		.unit(2, Vector2i(4, 0)).count(4) 		.unit(2, Vector2i(6, 2)).count(5) 		.unit(2, Vector2i(5, 3)).count(6) 		.site(&"A", Vector2i(7, 3), "Site A") 		.scenario()
	if not _sandbox.start_battle(scenario, 1):
		printerr("forest_labels: the scenario is invalid")
		return
	await _wait_for_opening()


func _inactive_unit_icon(feed: TurnFeed) -> ActorIcon:
	var state := _sandbox.state
	for icon: ActorIcon in feed.icons():
		if state.unit(icon.actor_id()) != null and not state.turns.is_active(icon.actor_id()):
			return icon
	return null


func _hud() -> SandboxHud:
	return _sandbox.get_node("SandboxHud") as SandboxHud


func _controller() -> SandboxController:
	return _sandbox.get_node("SandboxController") as SandboxController


func _wait_while_busy() -> void:
	var waited := 0.0
	while _sandbox.is_busy() and waited < OPENING_TIMEOUT_SECONDS:
		await create_timer(0.1).timeout
		waited += 0.1


func _wait_for_opening() -> void:
	await process_frame
	await process_frame
	await _wait_while_busy()


func _args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "true"
	return result
