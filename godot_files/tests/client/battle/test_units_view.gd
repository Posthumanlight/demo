extends GutTest
## UnitsView as the data source of the event animations: each unit's visual and VFX tint.

var _state: BattleState
var _stage: UnitsView
var _factory: FakeFigureFactory


func before_each() -> void:
	_state = BattleBuilder.new().map(["....", "...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).build()
	_factory = FakeFigureFactory.new()
	var visual := UnitVisualDef.new()
	visual.unit_id = &"u1"
	visual.vfx_tint = Color.RED
	_factory.visuals[&"u1"] = visual
	_stage = UnitsView.new()
	add_child_autofree(_stage)
	_stage.build(_state, SidePalette.new(), _factory)


func test_visual_for_a_living_unit() -> void:
	assert_eq(_stage.visual_for(1).unit_id, &"u1")
	assert_eq(_stage.vfx_tint(1), Color.RED)


func test_units_view_tint_defaults_without_visual() -> void:
	assert_null(_stage.visual_for(2))
	assert_eq(_stage.vfx_tint(2), UnitVisualDef.new().vfx_tint)


func test_units_view_visual_for_corpse() -> void:
	_state.kill_unit(_state.unit(1))
	assert_eq(_stage.visual_for(1).unit_id, &"u1")


func test_unknown_unit_has_no_visual() -> void:
	assert_null(_stage.visual_for(99))
	assert_eq(_stage.vfx_tint(99), UnitVisualDef.new().vfx_tint)
