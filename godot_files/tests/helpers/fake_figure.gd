class_name FakeFigure
extends UnitFigure
## A UnitFigure that records what it was asked to play (test-only). Returns `timing` for every play
## (FigureTiming.none() to exercise the no-clip fallbacks).

var calls: Array[String] = []
var timing := FigureTiming.new(0.05, 0.02, 0.05)


func play(action: StringName) -> FigureTiming:
	calls.append(String(action))
	return timing


func set_moving(moving: bool) -> void:
	calls.append("moving:%s" % moving)


func top_height() -> float:
	return 1.0


func body_radius() -> float:
	return 0.2


func played(action: StringName) -> bool:
	return calls.has(String(action))
