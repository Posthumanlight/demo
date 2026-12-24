class_name PathWalk
extends RefCounted
## Walks a view along a path of cells, turning it into every step: units on the battle board, heroes on the adventure map.

const DIAGONAL_FACTOR := 1.4


## Returns when the view has arrived. `place`: Callable(cell: Vector2i) -> Vector3, where the view stands on a cell.
static func run(view: UnitView, from: Vector2i, path: Array[Vector2i], place: Callable, step_seconds: float) -> void:
	view.figure().set_moving(true)
	var tween := view.create_tween()
	var previous := from
	for cell in path:
		var target: Vector3 = place.call(cell)
		var seconds := step_seconds * (DIAGONAL_FACTOR if GridMath.is_diagonal(cell - previous) else 1.0)
		tween.tween_callback(view.face.bind(target))
		tween.tween_property(view, "position", target, seconds)
		previous = cell
	await tween.finished
	view.figure().set_moving(false)
