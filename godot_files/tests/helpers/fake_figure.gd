class_name FakeFigure
extends UnitFigure
## A UnitFigure that records what it was asked to play (test-only). Returns `timing` for every play
## (FigureTiming.none() to exercise the no-clip fallbacks).

const BODY_RADIUS := 0.2

var calls: Array[String] = []
var timing := FigureTiming.new(0.05, 0.02, 0.05)


func play(action: StringName, _option := 0) -> FigureTiming:
	calls.append(String(action))
	return timing


func set_moving(moving: bool) -> void:
	calls.append("moving:%s" % moving)


func top_height() -> float:
	return 1.0


func hit_volume() -> HitVolume:
	return HitVolume.new().add(Vector3.ZERO, Vector3(0.0, top_height(), 0.0), BODY_RADIUS)


func played(action: StringName) -> bool:
	return calls.has(String(action))
