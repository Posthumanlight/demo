class_name CameraMath
extends RefCounted
## Pure camera geometry (docs/design/camera.md): zoom -> distance and pitch, pose -> transform, screen rays,
## pinch scale -> zoom. No Nodes: the rig computes its target from these, tests check them directly.


## Exponential distance, so every zoom step feels the same: min at zoom 0, max at zoom 1.
## A max not above min (a tiny area) gives min at every zoom.
static func distance_at(zoom: float, min_distance: float, max_distance: float) -> float:
	if max_distance <= min_distance:
		return min_distance
	return min_distance * pow(max_distance / min_distance, zoom)


## The zoom at which the camera is `distance` away: the inverse of distance_at, limited to what the zoom can reach.
static func zoom_for_distance(distance: float, min_distance: float, max_distance: float) -> float:
	if distance <= min_distance or max_distance <= min_distance:
		return 0.0
	return minf(log(distance / min_distance) / log(max_distance / min_distance), 1.0)


## Pitch below the horizon, in radians: flatter when zoomed in.
static func pitch_at(profile: CameraProfile, zoom: float) -> float:
	return deg_to_rad(lerpf(profile.pitch_near_degrees, profile.pitch_far_degrees, zoom))


static func transform_for(pose: CameraPose, profile: CameraProfile, max_distance: float) -> Transform3D:
	var pitch := pitch_at(profile, pose.zoom)
	var distance := distance_at(pose.zoom, profile.min_distance, max_distance)
	var offset := Basis(Vector3.UP, pose.yaw) * Vector3(0.0, sin(pitch), cos(pitch)) * distance
	return Transform3D(Basis(), pose.focus + offset).looking_at(pose.focus, Vector3.UP)


## Distance at which an area of `area_size` (world X by Z) fits on screen, seen from the far pitch.
static func fit_distance(area_size: Vector2, fov_degrees: float, margin: float) -> float:
	var extent := maxf(area_size.x, area_size.y * 1.4) * 0.5
	return extent / tan(deg_to_rad(fov_degrees * 0.5)) * margin


## World direction of the ray through `screen_pos`, for a perspective camera with a vertical FOV
## (Camera3D's default KEEP_HEIGHT), placed at `transform`.
static func screen_ray_direction(transform: Transform3D, fov_degrees: float, viewport_size: Vector2,
		screen_pos: Vector2) -> Vector3:
	var tan_half := tan(deg_to_rad(fov_degrees * 0.5))
	var aspect := viewport_size.x / viewport_size.y if viewport_size.y > 0.0 else 1.0
	var ndc := Vector2(screen_pos.x / viewport_size.x * 2.0 - 1.0, 1.0 - screen_pos.y / viewport_size.y * 2.0)
	var local := Vector3(ndc.x * tan_half * aspect, ndc.y * tan_half, -1.0)
	return (transform.basis * local).normalized()


## The ground point under `screen_pos`, or null.
static func ground_under(transform: Transform3D, fov_degrees: float, viewport_size: Vector2,
		screen_pos: Vector2) -> Variant:
	return GroundPlane.intersect(transform.origin,
			screen_ray_direction(transform, fov_degrees, viewport_size, screen_pos))


## Zoom change for a pinch whose finger spread grew by `scale` (2 = twice as far apart = closer).
static func zoom_delta_for_scale(scale: float, min_distance: float, max_distance: float) -> float:
	if scale <= 0.0 or max_distance <= min_distance:
		return 0.0
	return -log(scale) / log(max_distance / min_distance)
