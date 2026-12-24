extends GutTest
## A hero's route drawn on the map (docs/ui/match-screen.md §2).

var _rules := AdventureRules.load_default()
var _view: RouteView


func before_each() -> void:
	_view = add_child_autofree(RouteView.new())


func _route(state: AdventureState, target: Vector2i) -> HeroRoute:
	return AdventureServices.create_default().planner.plan(state, state.hero(1), target)


func _counts() -> Array:
	return [_view.count(RouteView.Kind.TODAY), _view.count(RouteView.Kind.LATER), _view.count(RouteView.Kind.STOP),
			_view.count(RouteView.Kind.TARGET)]


func test_route_kinds() -> void:
	var state := MatchFixtures.state(_rules)
	var near := _route(state, MatchFixtures.MINE_ENTRANCE)
	_view.show_route(near)
	assert_eq(_counts(), [8, 0, 0, 1], "every tile is marked once, the last one as the target")
	# Into C and D, where the other two stand: two stops on the way.
	var far := _route(state, Vector2i(30, 4))
	_view.show_route(far)
	assert_eq(_counts(), [far.day_of_step.count(0) - 1, far.path.size() - far.day_of_step.count(0) - 2, 2, 1])
	_view.show_route(null)
	assert_eq(_counts(), [0, 0, 0, 0])


## A fight on the target tile matters more than that it is the target.
func test_a_stop_on_the_target_is_a_stop() -> void:
	_view.show_route(_route(MatchFixtures.state(_rules), Vector2i(14, 1)))
	assert_eq([_view.count(RouteView.Kind.STOP), _view.count(RouteView.Kind.TARGET)], [1, 0])


func test_few_draw_calls() -> void:
	_view.show_route(_route(MatchFixtures.state(_rules), Vector2i(30, 4)))
	_view.show_route(_route(MatchFixtures.state(_rules), Vector2i(30, 4)))
	assert_eq(_view.get_child_count(), 4, "one per kind, however long the way is")


func test_marks_grow_in_the_strategic_look() -> void:
	_view.set_strategic(true)
	_view.show_route(_route(MatchFixtures.state(_rules), MatchFixtures.MINE_ENTRANCE))
	assert_eq(_view.mark_scale(), RouteView.STRATEGIC_SCALE, "a new route keeps the look")
	_view.set_strategic(false)
	assert_eq(_view.mark_scale(), 1.0)
	assert_eq(_counts(), [8, 0, 0, 1])


func test_an_unwalkable_today_is_shown_as_later() -> void:
	var state := MatchFixtures.state(_rules)
	state.hero(1).moves = 0
	_view.show_route(_route(state, MatchFixtures.MINE_ENTRANCE))
	assert_eq(_counts(), [0, 8, 0, 1])
