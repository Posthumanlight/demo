extends SceneTree
## Screenshots of a match on the adventure map, for checking its look. Windowed:
##   godot --path godot_files -s res://tools/match_capture.gd -- --capture=<dir> [--template=border_duel] [--seed=1]
##       [--states=start,route] [--window=WxH] [--ui=<percent>] [--hud=0]
## Saves `<dir>/match_<state>_<window width>_<ui>.png` and prints what each picture costs (render_cost.gd). States:
##   curtain     between two players
##   start       the beginning of a turn
##   guards      where most guards stand close together, from `--distance=<n>` (default: as far away as a turn starts)
##   route       a way of more than a day, with a fight on it if there is one
##   walk        the hero on that way
##   market, hire, chest, talents   the windows, with something chosen
##   vote        turns one after another
##   strategic   the whole map
##   clash       the curtain after two players got in each other's way

const ToolArgs := preload("res://tools/tool_args.gd")
const RenderCost := preload("res://tools/render_cost.gd")
const SCENE := "res://client/adventure/match/match_screen.tscn"
const STATES: Array[String] = ["curtain", "start", "guards", "route", "walk", "market", "hire", "chest", "talents", "vote",
		"strategic", "clash"]
## Time for the camera and the layout to settle.
const SETTLE_SECONDS := 0.8
## Half the land seen at the beginning of a turn, about.
const AROUND := Vector2i(14, 8)

var _screen: MatchScreen


func _initialize() -> void:
	var args := ToolArgs.parse()
	var states := String(args.get("states", ",".join(STATES))).split(",", false)
	var window := String(args.get("window", "1280x720")).split("x")
	if not args.has("capture") or window.size() != 2 \
			or not Array(states).all(func(state: String) -> bool: return STATES.has(state)):
		printerr("usage: -- --capture=<dir> [--template=<id>] [--seed=<n>] [--states=%s] [--window=WxH] [--ui=<percent>]"
				% ",".join(STATES))
		quit(1)
		return
	_run(args, states, Vector2i(window[0].to_int(), window[1].to_int()))


func _run(args: Dictionary, states: PackedStringArray, window: Vector2i) -> void:
	var dir := String(args["capture"])
	var ui := int(args.get("ui", "100"))
	DirAccess.make_dir_recursive_absolute(dir)
	DisplayServer.window_set_size(window)
	RenderCost.unlock_frame_rate()
	await process_frame
	root.content_scale_factor = UiScale.factor(ui, root.size, root.content_scale_size, 0, false)
	var rules := AdventureRules.load_default()
	var templates: Dictionary = WorldTemplateLibrary.load_all(WorldTemplateLibrary.DEFAULT_DIR, rules).value
	var made := WorldGenerator.new(rules).generate(WorldGenRequest.create(
			templates[StringName(args.get("template", "border_duel"))], String(args.get("seed", "1")).to_int()))
	_screen = load(SCENE).instantiate()
	_screen.setup(made.value.map, rules)
	root.add_child(_screen)
	await process_frame
	(_screen.get_node("Hud") as CanvasLayer).visible = String(args.get("hud", "1")) != "0"
	for state in STATES:
		if not states.has(state) and state != "curtain":
			continue
		await _prepare(state)
		if state != "walk":
			await create_timer(SETTLE_SECONDS).timeout
		await RenderingServer.frame_post_draw
		if states.has(state):
			var path := dir.path_join("match_%s_%d_%d.png" % [state, window.x, ui])
			root.get_texture().get_image().save_png(path)
			print("saved %s  %s" % [path, await RenderCost.measure(self)])
	quit()


func _prepare(state: String) -> void:
	var hud := _screen.get_node("Hud") as MatchHud
	match state:
		"start":
			_lift_curtain()
		"guards":
			_lift_curtain()
			(_screen.get_node("CameraRig") as CameraRig).glide_to(
					BoardCoords.cell_center(_most_guards(_screen.map)),
					float(ToolArgs.parse().get("distance", MatchScreen.TURN_DISTANCE)))
		"route":
			_lift_curtain()
			_point_far_away()
		"walk":
			_lift_curtain()
			if _screen.get_node("Route").count(RouteView.Kind.TARGET) == 0:
				_point_far_away()
			await create_timer(SETTLE_SECONDS).timeout
			hud.move_pressed.emit()
			await create_timer(1.0).timeout
		"market":
			await _open_window_of(&"market")
			for picker in _screen.find_children("*", "AmountPicker", true, false):
				picker.value = 5
		"hire":
			await _open_window_of(&"mercenary_camp")
			# Two of the first type are in the army already, and some more are chosen.
			for value: int in [2, 3]:
				(_screen.find_children("*", "AmountPicker", true, false)[0] as AmountPicker).value = value
				if value == 2:
					(_screen.find_children("*", "HireScreen", true, false)[0] as HireScreen).order_chosen()
				await process_frame
		"chest":
			await _open_window_of(&"treasure_chest")
		"talents":
			await _settle()
			var hero := _view().hero(1)
			for talent: StringName in [&"logistics_1", &"commerce_1"]:
				hero.learn(talent)
			hero.experience = _view().rules.hero_growth.thresholds[2]
			hud.show_hero(_view(), 1)
			hud.level_pressed.emit()
		"vote":
			_lift_curtain()
			_close_windows()
			_screen.adventure.mode = AdventureMatch.Mode.SEQUENTIAL
			hud.show_votes(_screen.adventure, 1)
		"strategic":
			_lift_curtain()
			_close_windows()
			_screen.show_strategic(true)
			(_screen.get_node("CameraRig") as CameraRig).snap()
		"clash":
			_lift_curtain()
			_close_windows()
			var truth := _screen.adventure.state
			var clash := TurnClash.create(1, 2, TurnClash.Kind.USED, truth.map.guards[0].id)
			HandoverPanel.open_over(_screen, "Player 1 · Day 1", MatchText.news([TurnsClashedEvent.new(clash)], 1, truth),
					MatchScreen.PALETTE.color_for(1))


## Waits for the hero, closing every window on its way.
func _settle() -> void:
	_lift_curtain()
	while _screen.is_busy():
		_close_windows()
		await process_frame


## Puts the hero at the first object of a kind and opens its window.
func _open_window_of(def_id: StringName) -> void:
	await _settle()
	for item in _view().map.objects:
		if item.def_id == def_id and not _view().is_taken(item.id):
			_view().hero(1).cell = _view().index.object_def(item.id).entrance_cell(item.anchor)
			_screen.tapped.emit(item.anchor, Vector2.ZERO)
			return
	printerr("no %s on this map" % def_id)


func _view() -> AdventureState:
	return _screen.services.engine.view_of(_screen.adventure, 1)


## The guard with most others around it.
static func _most_guards(map: AdventureMapDef) -> Vector2i:
	var best := CellPicker.NO_CELL
	var most := 0
	for guard in map.guards:
		var seen := Rect2i(guard.cell - AROUND, AROUND * 2 + Vector2i.ONE)
		var count := map.guards.filter(func(other: AdventureGuard) -> bool: return seen.has_point(other.cell)).size()
		if count > most:
			most = count
			best = guard.cell
	return best


func _point_far_away() -> void:
	var target := _far_target(_screen.services.engine.view_of(_screen.adventure, 1))
	_screen.tapped.emit(target, root.get_visible_rect().size * Vector2(0.55, 0.55))


func _lift_curtain() -> void:
	if _screen.hot_seat.curtain() != null:
		_screen.hot_seat.curtain().started.emit()
		_screen.hot_seat.curtain().queue_free()


func _close_windows() -> void:
	for window in _screen.find_children("*", "CanvasLayer", true, false):
		if window is ModalPanel:
			window.close()


## An object two or three days away, behind a fight if possible.
func _far_target(state: AdventureState) -> Vector2i:
	var best := CellPicker.NO_CELL
	var best_score := -1
	for item in state.map.objects:
		var cell := state.index.object_def(item.id).entrance_cell(item.anchor)
		var way := _screen.services.planner.plan(state, state.hero(1), cell)
		if way == null or way.days() > 3:
			continue
		var score := way.path.size() + (100 if way.stops.size() == 1 else 0)
		if score > best_score:
			best_score = score
			best = item.anchor
	return best
