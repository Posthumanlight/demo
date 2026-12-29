class_name HeroController
extends Node
## One player's turn on the map (docs/ui/match-screen.md §2): tap a hero to select it, tap a place to see the route, tap it again
## (or press Move) to walk. `perform` is the one way an order of the player, from here or from a window, goes to AdventureEngine and
## back on screen. Between turns, while something moves and while a window is open taps do nothing.

var _services: AdventureServices
var _adventure: AdventureMatch
var _stage: MatchStage
var _route_view: RouteView
var _hud: MatchHud
var _windows: MatchWindows
var _events := EventPlayer.new()

## Who plays; 0 = nobody.
var _player := 0
var _selected := 0
var _busy := false
var _route: HeroRoute
## Hero id -> where it is going, kept from day to day.
var _targets: Dictionary[int, Vector2i] = {}
## How many orders are being shown, one inside the other: a window opened by one can give the next.
var _performing := 0
## Heroes that went up a level meanwhile.
var _levelled: Array[int] = []
## Hero id -> where it was last sent this turn, in case the day is rewound.
var _sent: Dictionary[int, Vector2i] = {}


## `window_parent`: every window is a child of it.
func setup(services: AdventureServices, adventure: AdventureMatch, stage: MatchStage, route_view: RouteView, hud: MatchHud,
		screens: InteractionScreens, window_parent: Node) -> void:
	_services = services
	_adventure = adventure
	_stage = stage
	_route_view = route_view
	_hud = hud
	_windows = MatchWindows.new(screens, window_parent, _context)
	stage.register_animations(_events)
	hud.register_animations(_events)
	_windows.register(_events)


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
	# Of a guard's route: the tile next to it.
	var goal := _route.path[-1]
	var walk := MoveHeroOrder.new(_player, _selected, _route.today())
	_sent[_selected] = _targets[_selected]
	_hud.hide_tip()
	_show_route(null)
	_set_busy(true)
	var result: AdventureOrderResult = await perform(walk)
	_set_busy(false)
	if not result.is_ok():
		push_error("the planner's route was refused: %s" % result.message)
	if _view().hero(_selected).cell == goal:
		_targets.erase(_selected)
	_plan()


## Gives an order for the player whose turn it is and shows what came of it, with every window on the way; await it. Windows use it
## too, while the order that opened them is still being shown. A refused order changes nothing. Heroes that went up a level choose
## their talents when all of it is over, and are asked once, however many levels it were.
func perform(order: AdventureOrder) -> AdventureOrderResult:
	var result := _services.engine.submit(_adventure, order)
	if not result.is_ok():
		return result
	var outer := _windows.events
	_windows.events = result.events
	_performing += 1
	await _events.play(result.events)
	_performing -= 1
	_windows.events = outer
	_stage.place_taps()
	_hud.show_hero(_view(), _selected)
	for event in result.events:
		if event is HeroLevelledEvent and not _levelled.has((event as HeroLevelledEvent).hero_id):
			_levelled.append((event as HeroLevelledEvent).hero_id)
	if _performing == 0:
		await _choose_talents()
	return result


func _choose_talents() -> void:
	# The windows give orders too, so the list must be done with before the first one opens.
	var heroes := _levelled.duplicate()
	_levelled.clear()
	for hero_id: int in heroes:
		if not TalentOffers.of(_view(), _view().hero(hero_id)).is_empty():
			await _windows.open_talents(hero_id)


## What the selected hero knows and may learn.
func open_talents() -> void:
	if can_act() and _selected != 0:
		_set_busy(true)
		await _windows.open_talents(_selected)
		_set_busy(false)


func open_kingdom() -> void:
	if can_act():
		_set_busy(true)
		await _windows.open_kingdom()
		_set_busy(false)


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
				await _windows.open_place(hero.id, id, effect.window(def))
				_set_busy(false)
				return


## What every window gets to know and do.
func _context(hero_id: int) -> InteractionContext:
	var context := InteractionContext.new()
	context.state = _view()
	context.player = _player
	context.hero_id = hero_id
	context.unit_visuals = _hud.unit_visuals
	context.perform = perform
	return context
