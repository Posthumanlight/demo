class_name GroundPlane
extends RefCounted
## The one ray-vs-ground intersection of the client: boards and maps lie on the y = 0 plane.
## Pure math, never physics.


## Where the ray meets y = 0 (Vector3), or null if it runs parallel to or away from the ground.
static func intersect(origin: Vector3, direction: Vector3) -> Variant:
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
