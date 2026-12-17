class_name FakeFigureFactory
extends FigureFactory
## Builds FakeFigures (test-only) and remembers them by unit id, so tests can see what each unit played.

var figures: Dictionary[int, FakeFigure] = {}
var timing := FigureTiming.new(0.05, 0.02, 0.05)
var projectile_color := Color(1.0, 0.9, 0.4)


func make(unit: BattleUnit, _side_color: Color) -> UnitFigure:
	var figure := FakeFigure.new()
	figure.timing = timing
	figures[unit.id] = figure
	return figure
