class_name RoutePlanner
extends RefCounted
## Finds a hero's way to a place and splits it into days (docs/strategic design/map-turns-and-orders.md §4.5). It walks the
## way with the same step costs and contact rules as MoveHeroHandler, so today's part is an order the rules accept.

## A tile next to a guard counts this many times its cost: a way without a fight wins unless there is none.
const FIGHT_FACTOR := 100

var _contacts: Array[ContactRule]


func _init(contacts: Array[ContactRule]) -> void:
	_contacts = contacts


## Null if the hero can't get there, or stands there already. Never changes the state.
func plan(state: AdventureState, hero: AdventureHero, target: Vector2i) -> HeroRoute:
	if not state.map.in_bounds(target) or target == hero.cell or state.is_occupied(target, hero):
		return null
	var field := TileSearch.run(state.map.size, _costs(state, hero), PackedInt32Array([state.map.index(hero.cell)]))
	if not field.reached(target):
		return null
	var route := HeroRoute.new()
	route.path = field.path_to(target).slice(1)
	_end_at_guard(state, route, target)
	return route if _split(state, hero, route) else null


static func _costs(state: AdventureState, hero: AdventureHero) -> PackedInt32Array:
	var out := state.index.costs.duplicate()
	AdventureTravel.multiply_zones(out, state.map, state.living_guards(), FIGHT_FACTOR)
	for other in state.sorted_heroes():
		if other.player != hero.player:
			out[state.map.index(other.cell)] = TileSearch.BLOCKED
	return out


## Going to a guard means going up to it: the way ends on the first tile next to it.
static func _end_at_guard(state: AdventureState, route: HeroRoute, target: Vector2i) -> void:
	var guard := state.map.guard_at(target)
	if guard == null or state.is_beaten(guard.id):
		return
	for i in route.path.size():
		if state.index.guards_near(route.path[i]).has(guard.id):
			route.path.resize(i + 1)
			return


## Fills in the days and stops; false if a single step is more than the hero can walk in a day.
func _split(state: AdventureState, hero: AdventureHero, route: HeroRoute) -> bool:
	var day := 0
	var moves := hero.moves
	var at := hero.cell
	var gone: Dictionary[int, bool] = {}
	for i in route.path.size():
		var cost := state.step_cost(hero, at, route.path[i])
		if cost > moves:
			day += 1
			moves = hero.max_moves()
			if cost > moves:
				return false
		moves -= cost
		route.day_of_step.append(day)
		if day == 0 and route.stops.is_empty():
			route.today_steps = i + 1
		for rule in _contacts:
			var met := Array(rule.met(state, hero, at, route.path[i])).filter(
					func(id: int) -> bool: return not gone.has(id))
			if met.is_empty():
				continue
			route.stops[i] = rule
			if rule.clears_the_way():
				for id: int in met:
					gone[id] = true
			else:
				moves = 0
		at = route.path[i]
	while route.today_steps > 0 and state.is_occupied(route.path[route.today_steps - 1], hero):
		route.today_steps -= 1
	return true
