class_name HeroController
extends Node
## One player's turn on the map (docs/ui/match-screen.md §2): tap a hero to select it, tap a place to see the route, tap it again
## (or press Move) to walk. Every order goes through AdventureEngine and is shown from its events. Between turns, while something
## moves and while a window is open it does nothing.

var _services: AdventureServices
var _adventure: AdventureMatch
var _stage: MatchStage
var _route_view: RouteView
var _hud: MatchHud
var _screens: InteractionScreens
## Shows windows; every one is a child of it.
var _window_parent: Node
var _events := EventPlayer.new()

## Who plays; 0 = nobody.
var _player := 0
var _selected := 0
var _busy := false
var _route: HeroRoute
## Hero id -> where it is going, kept from day to day.
var _targets: Dictionary[int, Vector2i] = {}
## Hero id -> where it was last sent this turn, in case the day is rewound.
var _sent: Dictionary[int, Vector2i] = {}
## The events being shown, for windows that sum them up.
var _shown: Array[AdventureEvent] = []


func setup(services: AdventureServices, adventure: AdventureMatch, stage: MatchStage, route_view: RouteView, hud: MatchHud,
		screens: InteractionScreens, window_parent: Node) -> void:
	_services = services
	_adventure = adventure
	_stage = stage
	_route_view = route_view
	_hud = hud
	_screens = screens
	_window_parent = window_parent
	stage.register_animations(_events)
	hud.register_animations(_events)
	_events.register(ScreenOpenedEvent.TYPE, _on_screen_opened)
	_events.register(GuardMetEvent.TYPE, _on_guard_met)
	_events.register(HeroesMetEvent.TYPE, _on_heroes_met)


## A player's turn starts: its first hero is selected, and what was left of its route is shown again. `rewound`: its last turn
## didn't count, so the heroes want to go where they were sent then.
func begin(player: int, rewound := false) -> void:
	_player = player
	_busy = false
	var own := _view().heroes_of(player)
	for hero in own:
		if rewound and _sent.has(hero.id):
			_targets[hero.id] = _sent[hero.id]
		_sent.erase(hero.id)
	select(own[0].id if not own.is_empty() else 0)


## The turn is over.
func finish() -> void:
	_player = 0
	_show_route(null)
	_hud.hide_tip()


## While something moves or a window is open.
func is_busy() -> bool:
	return _busy


## Whether taps and buttons work now.
func can_act() -> bool:
	return _player != 0 and not _busy


## Also what the HUD's portraits do. 0 = nobody.
func select(hero_id: int) -> void:
	if not can_act():
		return
	_selected = hero_id
	_stage.heroes.select(hero_id)
	_hud.show_hero(_view(), hero_id)
	_hud.hide_tip()
	_plan()


func selected() -> int:
	return _selected


## A tap on the map. `at`: where on the screen, for tips.
func tap(cell: Vector2i, at: Vector2) -> void:
	if not can_act():
		return
	if cell == CellPicker.NO_CELL:
		_forget_target()
		return
	var state := _view()
	var there := state.hero_at(cell)
	if there != null and there.player == _player and there.id != _selected:
		select(there.id)
		return
	var hero := state.hero(_selected)
	if hero == null:
		_hud.tip(MatchText.place(state, cell), at)
		return
	var target := _target_of(state, cell)
	if target == hero.cell:
		_forget_target()
		_open_here(hero)
	elif _route != null and _targets.get(_selected) == target:
		move()
	else:
		_targets[_selected] = target
		_plan()
		if _route == null:
			_targets.erase(_selected)
			var taken := state.is_occupied(target, hero)
			_hud.tip(RejectionText.for_code(OrderResult.Code.TILE_TAKEN) if taken else MatchText.NO_WAY, at)
		else:
			_hud.tip(MatchText.route(_route, state, target, _adventure.mode), at)


## Walks today's part of the route shown.
func move() -> void:
	if not can_act() or _route == null or _route.today_steps == 0:
		return
	var result := _services.engine.submit(_adventure, MoveHeroOrder.new(_player, _selected, _route.today()))
	if not result.is_ok():
		push_error("the planner's route was refused: %s" % result.message)
		return
	# Of a guard's route: the tile next to it.
	var goal := _route.path[-1]
	_sent[_selected] = _targets[_selected]
	_set_busy(true)
	_hud.hide_tip()
	_show_route(null)
	_shown = result.events
	await _events.play(result.events)
	_shown = []
	_stage.place_taps()
	_set_busy(false)
	var hero := _view().hero(_selected)
	if hero.cell == goal:
		_targets.erase(_selected)
	_hud.show_hero(_view(), _selected)
	_plan()


## The map as the player knows it.
func _view() -> AdventureState:
	return _services.engine.view_of(_adventure, _player)


func _set_busy(on: bool) -> void:
	_busy = on
	_hud.set_busy(on)


## Shows the way to where the selected hero is going, if it is going anywhere.
func _plan() -> void:
	var hero := _view().hero(_selected)
	_show_route(_services.planner.plan(_view(), hero, _targets[_selected]) if hero != null and _targets.has(_selected) else null)


func _show_route(route: HeroRoute) -> void:
	_route = route
	_route_view.show_route(route)
	_hud.show_route(route)


func _forget_target() -> void:
	_targets.erase(_selected)
	_show_route(null)
	_hud.hide_tip()


## Tapping an object means its entrance.
static func _target_of(state: AdventureState, cell: Vector2i) -> Vector2i:
	var object := state.map.object_at(cell, state.rules)
	if object == null or state.is_taken(object.id):
		return cell
	return state.rules.object_def(object.def_id).entrance_cell(object.anchor)


## The window of what the hero stands at, again. Only looking: nothing is visited a second time.
func _open_here(hero: AdventureHero) -> void:
	for id in _view().index.visited_at(hero.cell):
		if _view().is_taken(id):
			continue
		var def := _view().index.object_def(id)
		for effect in def.on_visit:
			if effect.window(def) != &"":
				_set_busy(true)
				await _on_screen_opened(ScreenOpenedEvent.new(_player, hero.id, id, effect.window(def)))
				_set_busy(false)
				return


func _on_screen_opened(event: ScreenOpenedEvent) -> void:
	var context := _context(event.hero_id)
	context.object_id = event.object_id
	for other in _shown:
		var gained := other as ResourceGainedEvent
		if gained != null and gained.object_id == event.object_id:
			context.gained[gained.resource] = context.gained.get(gained.resource, 0) + gained.amount
	await _screens.open(_window_parent, event.screen, context).closed


func _on_guard_met(event: GuardMetEvent) -> void:
	var context := _context(event.hero_id)
	context.guard_id = event.guard_id
	await _screens.open(_window_parent, &"guard", context).closed


func _on_heroes_met(event: HeroesMetEvent) -> void:
	var context := _context(event.hero_id)
	context.other_id = event.other_id
	await _screens.open(_window_parent, &"heroes_met", context).closed


func _context(hero_id: int) -> InteractionContext:
	var context := InteractionContext.new()
	context.state = _view()
	context.player = _player
	context.hero_id = hero_id
	return context
