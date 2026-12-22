class_name HitVolume
extends RefCounted
## A figure's body for melee contact: capsules in the figure's own space (front = +Z, feet at y 0, board metres).
## Plain geometry, no physics: a weapon is the line from its base to its tip, and contact is computed exactly when
## it is needed (StrikeContact). Figures build it from their current pose (UnitFigure.hit_volume).

var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _radii := PackedFloat32Array()


## Adds a capsule (from == to: a sphere). Returns itself, to chain.
func add(from: Vector3, to: Vector3, radius: float) -> HitVolume:
	_from.append(from)
	_to.append(to)
	_radii.append(radius)
	return self


func is_empty() -> bool:
	return _radii.is_empty()


## Distance from the weapon's line to the nearest surface; negative = inside. INF for an empty volume.
func gap(base: Vector3, tip: Vector3) -> float:
	var nearest := INF
	for i in _radii.size():
		var points := Geometry3D.get_closest_points_between_segments(_from[i], _to[i], base, tip)
		nearest = minf(nearest, points[0].distance_to(points[1]) - _radii[i])
	return nearest


## The point of the body's surface nearest to the weapon's line. A line through a capsule's axis counts as coming
## from its front.
func touch_point(base: Vector3, tip: Vector3) -> Vector3:
	var nearest := INF
	var point := Vector3.ZERO
	for i in _radii.size():
		var points := Geometry3D.get_closest_points_between_segments(_from[i], _to[i], base, tip)
		var toward := points[1] - points[0]
		if toward.length() - _radii[i] >= nearest:
			continue
		nearest = toward.length() - _radii[i]
		var direction := toward.normalized() if toward.length() > 0.001 else Vector3.BACK
		point = points[0] + direction * _radii[i]
	return point


## How far the body's front surface is from its centre at `height` (outside the body's height: its nearest capsule's).
func front_at(height: float) -> float:
	var front := -INF
	var fallback := 0.0
	var fallback_gap := INF
	for i in _radii.size():
		for t: float in [0.0, 1.0, _share_at_height(i, height)]:
			var center := _from[i].lerp(_to[i], t)
			var off := absf(height - center.y)
			if off < _radii[i]:
				front = maxf(front, center.z + sqrt(_radii[i] * _radii[i] - off * off))
			elif off - _radii[i] < fallback_gap:
				fallback_gap = off - _radii[i]
				fallback = center.z + _radii[i]
	return front if front > -INF else fallback


## Where along capsule `i` its axis is at `height` (0..1).
func _share_at_height(i: int, height: float) -> float:
	var rise := _to[i].y - _from[i].y
	return 0.0 if absf(rise) < 0.0001 else clampf((height - _from[i].y) / rise, 0.0, 1.0)
