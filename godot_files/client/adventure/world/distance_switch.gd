class_name DistanceSwitch
extends RefCounted
## Something that is on while the camera is far away. It goes on at one distance and off below a smaller one: the gap keeps a
## zoom that hovers there from flickering.

var on := false

var _enter: float
var _leave: float


func _init(enter: float, leave: float) -> void:
	_enter = enter
	_leave = leave


## True when it changed.
func update(distance: float) -> bool:
	var before := on
	on = distance >= (_leave if on else _enter)
	return on != before
