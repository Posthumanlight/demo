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
