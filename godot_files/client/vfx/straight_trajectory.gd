class_name StraightTrajectory
extends VfxTrajectory
## A straight line from source to destination.


func position_at(from: Vector3, to: Vector3, t: float) -> Vector3:
	return from.lerp(to, t)
