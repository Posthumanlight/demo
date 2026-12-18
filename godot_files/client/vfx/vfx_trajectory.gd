class_name VfxTrajectory
extends Resource
## How a travelling VFX piece moves from its source to its destination (docs/design/vfx.md). Stateless data and
## evaluator at once; a new path shape (arc, spiral) is one subclass.


## Where the piece is at `t` (0 = source, 1 = destination).
func position_at(_from: Vector3, _to: Vector3, _t: float) -> Vector3:
	push_error("VfxTrajectory.position_at not overridden")
	return Vector3.ZERO


## The direction the piece faces at `t`. Default: straight at the destination.
func facing_at(from: Vector3, to: Vector3, _t: float) -> Vector3:
	return (to - from).normalized()
