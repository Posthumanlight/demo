class_name BattleDeployment
extends RefCounted
## The deployment phase ("turn 0", docs/design/deployment.md): each side's deploy zone, the order in which the sides
## deploy, the side deploying now and which sides have pressed Ready. Plain data. Changed only by TurnSequencer
## (open, advance, finish) and ConfirmDeploymentHandler (mark_ready).
## A battle without deploy zones has none of this: it is never pending and starts round 1 at once.

## Zone per side (allied sides share one zone).
var _zones: Dictionary[int, DeployZone] = {}
var _sides := PackedInt32Array()
var _index := -1
var _ready: Dictionary[int, bool] = {}
var _finished := false


static func from_zones(zones: Array[DeployZone]) -> BattleDeployment:
	var d := new()
	for zone in zones:
		if zone == null:
			continue
		for side in zone.sides:
			d._zones[side] = zone
	return d


func has_zones() -> bool:
	return not _zones.is_empty()


## The battle has zones and its deployment has not opened yet.
func is_pending() -> bool:
	return has_zones() and _index < 0 and not _finished


## A side is deploying now.
func is_open() -> bool:
	return _index >= 0 and not _finished


func is_finished() -> bool:
	return _finished


## The side deploying now; 0 when the phase isn't open (real sides are 1 and up).
func current_side() -> int:
	return _sides[_index] if is_open() else 0


## The sides in deploying order (fixed by open).
func sides() -> PackedInt32Array:
	return _sides.duplicate()


## The side's deploy zone, or null if it has none.
func zone_for(side: int) -> DeployZone:
	return _zones.get(side)


## Opens the phase: `p_sides` deploy in this order, the first one now.
func open(p_sides: PackedInt32Array) -> void:
	_sides = p_sides.duplicate()
	_index = 0
	_ready.clear()


func mark_ready(side: int) -> void:
	_ready[side] = true


func is_ready(side: int) -> bool:
	return _ready.get(side, false)


## Moves to the next side and returns it, or finishes the phase and returns 0 after the last one.
func advance() -> int:
	_index += 1
	if _index >= _sides.size():
		finish()
		return 0
	return _sides[_index]


func finish() -> void:
	_finished = true
