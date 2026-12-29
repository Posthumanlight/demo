extends GutTest
## The way a hero would take to a far place, day by day (docs/strategic design/map-turns-and-orders.md §4.5).

var _rules := AdventureRules.load_default()
var _state: AdventureState
var _planner := RoutePlanner.new(ContactRules.create_default())


func before_each() -> void:
	_state = MatchFixtures.state(_rules)


func _plan(target: Vector2i, hero := 1) -> HeroRoute:
	return _planner.plan(_state, _state.hero(hero), target)


## Movement points per day of a route.
func _spent(route: HeroRoute) -> Dictionary:
	var out := {}
	var at := _state.hero(1).cell
	for i in route.path.size():
		out[route.day_of_step[i]] = out.get(route.day_of_step[i], 0) + _state.index.step_cost(at, route.path[i])
		at = route.path[i]
	return out


func test_route_within_a_day() -> void:
	var route := _plan(MatchFixtures.MINE_ENTRANCE)
	assert_eq([route.path.size(), route.days(), route.stops.size()], [9, 1, 0])
	assert_eq(route.path.back(), MatchFixtures.MINE_ENTRANCE)
	assert_eq(route.today(), route.path)
	assert_eq(_spent(route), {0: 42})


func test_long_routes_split_into_days() -> void:
	_state = MatchFixtures.only_hero(_state, 1)
	var route := _plan(Vector2i(30, 4))
	assert_eq(route.days(), 3)
	var spent := _spent(route)
	assert_eq(spent[0] + spent[1] + spent[2], 124)
	assert_between(spent[0], 55, 60)
	assert_between(spent[1], 55, 60)
	assert_eq(route.today().size(), route.day_of_step.count(0))
	_state.hero(1).moves = 3
	assert_eq(_plan(Vector2i(30, 4)).today(), [] as Array[Vector2i], "too tired for a single step")
	assert_eq(_plan(Vector2i(30, 4)).day_of_step[0], 1)


func test_hostile_territory_ends_the_day() -> void:
	var route := _plan(Vector2i(30, 4))
	var stops := route.stops.keys()
	assert_eq(stops.map(func(step: int) -> int: return _state.map.territory_at(route.path[step])), [2, 3])
	for step: int in stops:
		assert_is(route.stops[step], HeroContact)
		assert_ne(_state.map.territory_at(route.path[step - 1]), _state.map.territory_at(route.path[step]), "the border")
		assert_eq(route.day_of_step[step + 1], route.day_of_step[step] + 1)


func test_goes_around_guards() -> void:
	assert_eq(_plan(Vector2i(15, 1)).stops.size(), 0)


func test_guarded_target_shows_the_fight() -> void:
	var route := _plan(Vector2i(14, 1))
	assert_eq(route.stops.keys(), [route.path.size() - 1], "as late as possible")
	assert_is(route.stops[route.path.size() - 1], GuardContact)


func test_a_guard_as_target_means_walking_up_to_it() -> void:
	var route := _plan(Vector2i(13, 1))
	assert_eq(route.stops.keys(), [route.path.size() - 1])
	assert_true(_state.index.guards_near(route.path[-1]).has(MatchFixtures.GUARD))
	assert_ne(route.path[-1], Vector2i(13, 1))
	assert_eq(route.day_of_step.size(), route.path.size())
	assert_eq(route.today(), route.path)


func test_a_beaten_guard_does_not_stop_twice() -> void:
	# Straight through the guard's surroundings: the only way in is the row next to the mountain.
	_state.hero(1).cell = Vector2i(11, 1)
	var route := _plan(Vector2i(13, 1))
	assert_eq(route.stops.size(), 1)
	_state.beat(MatchFixtures.GUARD)
	assert_eq(_plan(Vector2i(13, 1)).stops.size(), 0)


## The way into B leads past one guard, and it ends beside another.
func test_two_fights_in_one_day() -> void:
	_state = MatchFixtures.state_on(MatchFixtures.guarded_crossing(_rules), _rules)
	var route := _plan(Vector2i(12, 1))
	assert_eq([route.stops.size(), route.days()], [2, 1])
	assert_lte(_spent(route)[0], 60)


## An order ends at the first fight, even if the hero can go on after it.
func test_today_ends_at_the_first_fight() -> void:
	_state = MatchFixtures.state_on(MatchFixtures.guarded_crossing(_rules), _rules)
	var route := _plan(Vector2i(12, 1))
	assert_eq(route.today_steps, (route.stops.keys()[0] as int) + 1)
	assert_eq(route.day_of_step[route.today_steps], 0, "the rest is still today's")


func test_no_way() -> void:
	_state.add_hero(1, _rules.hero(&"leontius"), Vector2i(4, 4))
	for target: Vector2i in [Vector2i(7, 1), Vector2i(2, 2), Vector2i(-1, 0), Vector2i(2, 4), Vector2i(4, 4), Vector2i(20, 7)]:
		assert_null(_plan(target), "%s: a mountain, a building, off the map, where it stands, an own and another hero" % target)


## The day ends where another own hero stands: the hero stops before it.
func test_today_never_ends_on_an_own_hero() -> void:
	_state = MatchFixtures.only_hero(_state, 1)
	var free := _plan(Vector2i(24, 7)).today()
	_state.add_hero(1, _rules.hero(&"leontius"), free[-1])
	var today := _plan(Vector2i(24, 7)).today()
	assert_eq(today, free.slice(0, -1))


func _border_duel() -> AdventureState:
	var map: AdventureMapDef = WorldGenerator.new(_rules).generate(
			WorldGenRequest.create(WorldGenFixtures.shipped(&"border_duel", _rules), 1)).value.map
	return MatchFixtures.state_on(map, _rules)


## What the route promises for today is what the rules let the hero do.
func test_today_is_what_the_hero_really_walks() -> void:
	var morning := _border_duel()
	var map := morning.map
	var handler := MoveHeroHandler.new(ContactRules.create_default(), null)
	var tried := 0
	var wrong := []
	for tile in range(0, map.terrain.size(), map.terrain.size() / 300):
		var target := Vector2i(tile % map.size.x, tile / map.size.x)
		var route := _planner.plan(morning, morning.hero(1), target)
		if route == null:
			continue
		tried += 1
		var state := morning.copy()
		var order := MoveHeroOrder.new(1, 1, route.today())
		if not handler.validate(state, order).is_ok():
			wrong.append([target, handler.validate(state, order).message])
			continue
		handler.apply(state, order)
		if state.hero(1).cell != route.today().back():
			wrong.append([target, "stopped early"])
	assert_gt(tried, 150)
	assert_eq(wrong, [])


## Fights and tired evenings included, the hero is there on the day the route names.
func test_the_promised_days_come_true() -> void:
	var morning := _border_duel()
	var map := morning.map
	var tried := 0
	var fights := 0
	var wrong := []
	for tile in range(0, map.terrain.size(), map.terrain.size() / 150):
		var target := Vector2i(tile % map.size.x, tile / map.size.x)
		var route := _planner.plan(morning, morning.hero(1), target)
		if route == null or map.guard_at(target) != null:
			continue
		tried += 1
		fights += route.stops.size()
		var days := _days_to(morning.copy(), target)
		if days != route.days():
			wrong.append([target, route.days(), days])
	assert_gt(tried, 75)
	assert_gt(fights, 20)
	assert_eq(wrong, [])


## How many days hero 1 really needs, going on every day; -1 = it never arrives.
func _days_to(state: AdventureState, target: Vector2i) -> int:
	var handler := MoveHeroHandler.new(ContactRules.create_default(), null)
	var hero := state.hero(1)
	var days := 1
	for order in 100:
		if hero.cell == target:
			return days
		var today := _planner.plan(state, hero, target).today()
		if today.is_empty():
			days += 1
			hero.moves = hero.max_moves()
		else:
			handler.apply(state, MoveHeroOrder.new(1, 1, today))
	return -1
