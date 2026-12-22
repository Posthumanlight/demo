extends GutTest
## UnitView: one unit on the board: its figure, a side-coloured base ring and the name/count label.

var _view: UnitView
var _figure: FakeFigure


func before_each() -> void:
	_figure = FakeFigure.new()
	_view = UnitView.create(_figure, 1, Color.GREEN)
	add_child_autofree(_view)


func test_ring_has_the_side_colour() -> void:
	assert_eq(_view.ring_color(), Color.GREEN)


func test_label_text() -> void:
	_view.set_label("Magi x3")
	assert_eq(_view.label_text(), "Magi x3")


func test_label_is_a_world_label() -> void:
	var label := _view._label
	assert_true(label.no_depth_test)
	assert_eq(label.render_priority, RenderOrder.LABEL)
	assert_eq(label.outline_render_priority, RenderOrder.LABEL_OUTLINE)


func test_label_sits_above_the_figure() -> void:
	assert_almost_eq(_view.label_height(), 1.35, 0.0001)


func test_figure_accessor() -> void:
	assert_eq(_view.figure(), _figure)


func test_facing_its_own_position_is_a_no_op() -> void:
	_view.face(_view.position)
	assert_eq(_figure.rotation, Vector3.ZERO)


func test_facing_turns_the_figure_not_the_view() -> void:
	_view.face(_view.position + Vector3(1.0, 0.0, 0.0))
	assert_almost_eq(_figure.rotation.y, PI / 2.0, 0.0001, "+Z forward turned toward +X")
	assert_eq(_view.rotation, Vector3.ZERO)


func _label_position() -> Vector3:
	return _view._label.position


## A lunge and a knock move the figure only: the view, its ring and its label stay on the unit's cell.
func test_a_lunge_moves_only_the_figure() -> void:
	var label := _label_position()
	_view.set_lunge(Vector3(0.3, 0.0, 0.0), _view.begin_lunge())
	assert_eq(_figure.position, Vector3(0.3, 0.0, 0.0))
	assert_eq(_view.position, Vector3.ZERO)
	assert_eq(_view._ring.position, Vector3(0.0, UnitView.RING_LIFT, 0.0))
	assert_eq(_label_position(), label)


func test_a_new_lunge_replaces_a_running_one() -> void:
	var first := _view.begin_lunge()
	_view.set_lunge(Vector3(0.3, 0.0, 0.0), first)
	var second := _view.begin_lunge()
	_view.set_lunge(Vector3(0.1, 0.0, 0.0), second)
	_view.set_lunge(Vector3(0.5, 0.0, 0.0), first)
	assert_eq(_figure.position, Vector3(0.1, 0.0, 0.0), "the old lunge no longer moves the figure")


func test_a_knock_pushes_the_figure_away_and_lets_it_return() -> void:
	_view.knock(Vector3(0.0, 0.0, 3.0))
	_view._knock_tween.custom_step(UnitView.KNOCK_OUT_SECONDS)
	assert_almost_eq(_figure.position.distance_to(Vector3(0.0, 0.0, UnitView.KNOCK)), 0.0, 0.001)
	_view._knock_tween.custom_step(UnitView.KNOCK_BACK_SECONDS + 0.01)
	assert_almost_eq(_figure.position.length(), 0.0, 0.0001)
	assert_eq(_view.position, Vector3.ZERO)


func test_a_bigger_unit_is_knocked_less() -> void:
	assert_almost_eq(UnitView.knock_distance(1), UnitView.KNOCK, 0.0001)
	assert_almost_eq(UnitView.knock_distance(2), UnitView.KNOCK / 2.0, 0.0001)


func test_a_lunge_and_a_knock_add_up() -> void:
	_view.set_lunge(Vector3(0.3, 0.0, 0.0), _view.begin_lunge())
	_view.knock(Vector3(0.0, 0.0, 1.0))
	_view._knock_tween.custom_step(UnitView.KNOCK_OUT_SECONDS)
	assert_almost_eq(_figure.position.distance_to(Vector3(0.3, 0.0, UnitView.KNOCK)), 0.0, 0.001)


func test_turning_takes_a_moment_and_the_short_way_round() -> void:
	_view.face(Vector3(-0.1, 0.0, -1.0))  # just past half a turn to the left
	_view.turn_to(Vector3(0.1, 0.0, -1.0))
	_view._turn_tween.custom_step(UnitView.TURN_SECONDS * 0.5)
	assert_almost_eq(absf(angle_difference(_figure.rotation.y, PI)), 0.0, 0.0001, "through the back, not the front")
	_view._turn_tween.custom_step(UnitView.TURN_SECONDS)
	assert_almost_eq(absf(angle_difference(_figure.rotation.y, atan2(0.1, -1.0))), 0.0, 0.0001)


func test_facing_stops_a_running_turn() -> void:
	_view.turn_to(Vector3(1.0, 0.0, 0.0))
	_view.face(Vector3(0.0, 0.0, 1.0))
	await wait_seconds(UnitView.TURN_SECONDS + 0.1)
	assert_almost_eq(_figure.rotation.y, 0.0, 0.0001)
