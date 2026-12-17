extends GutTest
## FigureFactory: a unit gets its visual's model, or a placeholder block when it has none.

var _state: BattleState


func before_each() -> void:
	_state = BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).build()


func _catalog_for(unit_id: StringName) -> UnitVisualCatalog:
	var visual := UnitVisualDef.new()
	visual.unit_id = unit_id
	visual.scene = FakeModel.build({"Idle": 1.0})
	return UnitVisualCatalog.from_defs([visual]).value


func test_unit_with_a_visual_gets_a_model() -> void:
	var factory := FigureFactory.new(_catalog_for(_state.unit(1).type.id))
	var figure := autofree(factory.make(_state.unit(1), Color.RED)) as UnitFigure
	assert_true(figure is ModelFigure)
	assert_not_null(factory.visual_for(_state.unit(1)))


func test_unit_without_a_visual_gets_a_block() -> void:
	var factory := FigureFactory.new(_catalog_for(_state.unit(1).type.id))
	var figure := autofree(factory.make(_state.unit(2), Color.RED)) as UnitFigure
	assert_true(figure is BlockFigure)
	assert_null(factory.visual_for(_state.unit(2)))


func test_no_catalog_means_blocks() -> void:
	var figure := autofree(FigureFactory.new().make(_state.unit(1), Color.RED)) as UnitFigure
	assert_true(figure is BlockFigure)
