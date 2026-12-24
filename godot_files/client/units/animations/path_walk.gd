class_name PathWalk
extends RefCounted
## One walk of a view along a path of cells, turning into every step: units on the battle board, heroes on the adventure map.

const DIAGONAL_FACTOR := 1.4
## A hurried walk is this much faster.
const HURRY := 100.0

var _tween: Tween


## Returns when the view has arrived. `place`: Callable(cell: Vector2i) -> Vector3, where the view stands on a cell.
func run(view: UnitView, from: Vector2i, path: Array[Vector2i], place: Callable, step_seconds: float) -> void:
	view.figure().set_moving(true)
	_tween = view.create_tween()
	var previous := from
	for cell in path:
		var target: Vector3 = place.call(cell)
		var seconds := step_seconds * (DIAGONAL_FACTOR if GridMath.is_diagonal(cell - previous) else 1.0)
		_tween.tween_callback(view.face.bind(target))
		_tween.tween_property(view, "position", target, seconds)
		previous = cell
	await _tween.finished
	view.figure().set_moving(false)


## Nobody wants to watch it to the end.
func hurry() -> void:
	if _tween != null:
		_tween.set_speed_scale(HURRY)
