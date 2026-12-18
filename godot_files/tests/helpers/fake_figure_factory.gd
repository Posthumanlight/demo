class_name FakeFigureFactory
extends FigureFactory
## Builds FakeFigures (test-only) and remembers them by unit id, so tests can see what each unit played.
## `visuals` (unit type id -> visual) stands in for the visual catalog.

var figures: Dictionary[int, FakeFigure] = {}
var timing := FigureTiming.new(0.05, 0.02, 0.05)
var visuals: Dictionary[StringName, UnitVisualDef] = {}


func make(unit: BattleUnit, _side_color: Color) -> UnitFigure:
	var figure := FakeFigure.new()
	figure.timing = timing
	figures[unit.id] = figure
	return figure


func visual_for(unit: BattleUnit) -> UnitVisualDef:
	return visuals.get(unit.type.definition.id)
