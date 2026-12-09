class_name MinHeap
extends RefCounted
## Binary min-heap keyed by integer priority. Ties are broken by insertion
## order (first in, first out), which keeps pathfinding deterministic.

var _priorities := PackedInt64Array()
var _sequence := PackedInt64Array()
var _values: Array = []
var _next_seq := 0


func is_empty() -> bool:
	return _values.is_empty()


func size() -> int:
	return _values.size()


func push(priority: int, value: Variant) -> void:
	_priorities.append(priority)
	_sequence.append(_next_seq)
	_values.append(value)
	_next_seq += 1
	_sift_up(_values.size() - 1)


## Priority of the next value to pop. Heap must not be empty.
func peek_priority() -> int:
	return _priorities[0]


## Removes and returns the value with the lowest (priority, insertion order).
func pop() -> Variant:
	var top: Variant = _values[0]
	var last := _values.size() - 1
	_swap(0, last)
	_priorities.resize(last)
	_sequence.resize(last)
	_values.resize(last)
	if last > 0:
		_sift_down(0)
	return top


func _less(a: int, b: int) -> bool:
	if _priorities[a] != _priorities[b]:
		return _priorities[a] < _priorities[b]
	return _sequence[a] < _sequence[b]


func _swap(a: int, b: int) -> void:
	var p := _priorities[a]
	_priorities[a] = _priorities[b]
	_priorities[b] = p
	var s := _sequence[a]
	_sequence[a] = _sequence[b]
	_sequence[b] = s
	var v: Variant = _values[a]
	_values[a] = _values[b]
	_values[b] = v


func _sift_up(i: int) -> void:
	while i > 0:
		var parent := (i - 1) / 2
		if not _less(i, parent):
			return
		_swap(i, parent)
		i = parent


func _sift_down(i: int) -> void:
	var n := _values.size()
	while true:
		var smallest := i
		var left := 2 * i + 1
		var right := left + 1
		if left < n and _less(left, smallest):
			smallest = left
		if right < n and _less(right, smallest):
			smallest = right
		if smallest == i:
			return
		_swap(i, smallest)
		i = smallest
