class_name CameraRig
extends Node3D
## A generic camera rig (docs/design/camera.md): a target pose that inputs steer and a current pose that
## eases toward it, applied to its camera. Knows nothing about battles: the composition root frames an area
## (frame_area) and installs the inputs (CameraInput strategies).

## A multi-finger gesture began: any tap in progress must be dropped.
signal gesture_started

@export var profile: CameraProfile

## The camera it drives: set before the rig enters the tree, else its child "Camera3D", else a new child.
## It need not be a child: the rig sets its global transform.
var camera: Camera3D
## Where the camera is heading; inputs change it.
var target := CameraPose.new()
## Where the camera is now; eases toward `target` every frame.
var current := CameraPose.new()
## CameraInput strategies, asked in order. Untyped on purpose (keeps the rig's script references acyclic).
var inputs: Array = []

var _bounds := CameraBounds.new()
var _max_distance := 0.0


func _ready() -> void:
	if profile == null:
		profile = CameraProfile.new()
	if camera == null:
		camera = get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)
	camera.fov = profile.fov_degrees
	camera.near = profile.near_plane
	_max_distance = profile.min_distance


func _process(delta: float) -> void:
	for input in inputs:
		input.tick(delta, self)
	advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	for input in inputs:
		if input.handle(event, self):
			get_viewport().set_input_as_handled()
			return


## Frames `area` (world X by Z, on the ground): bounds = the area plus the margin, fully zoomed out on its
## centre (where the whole area fits), with no easing.
func frame_area(area: Rect2) -> void:
	_bounds = RectCameraBounds.new(area.grow(profile.bounds_margin))
	_max_distance = maxf(CameraMath.fit_distance(area.size, profile.fov_degrees, profile.fit_margin),
			profile.min_distance)
	camera.fov = profile.fov_degrees
	camera.near = profile.near_plane
	var centre := area.get_center()
	target = CameraPose.new(Vector3(centre.x, 0.0, centre.y), 1.0, target.yaw)
	snap()


## Zooms by `delta` (normalised; negative = closer), keeping the ground point under `screen_pos` there.
## An area that already fits from the nearest distance does not zoom (nor tilt).
func zoom_at(delta: float, screen_pos: Vector2) -> void:
	if _max_distance <= profile.min_distance:
		return
	var before: Variant = _ground_under(target, screen_pos)
	target.zoom = clampf(target.zoom + delta, 0.0, 1.0)
	var after: Variant = _ground_under(target, screen_pos)
	if before != null and after != null:
		target.focus += (before as Vector3) - (after as Vector3)
	target.focus = _bounds.clamp_focus(target.focus)


## Glides to `distance` from the ground (as near or far as the zoom reaches), looking at the same place.
func zoom_to_distance(distance: float) -> void:
	if _max_distance > profile.min_distance:
		target.zoom = CameraMath.zoom_for_distance(distance, profile.min_distance, _max_distance)


## Glides to a place on the ground, seen from `distance`.
func glide_to(place: Vector3, distance: float) -> void:
	target.focus = _bounds.clamp_focus(place)
	zoom_to_distance(distance)


## Drags the ground: the point under `from` ends up under `to`. `immediate` also moves the view itself by the
## same amount (no easing for the pan, so a grabbed point never lags the cursor); a zoom glide keeps easing.
func pan_screen(from: Vector2, to: Vector2, immediate := false) -> void:
	var grabbed: Variant = _ground_under(target, from)
	var landed: Variant = _ground_under(target, to)
	if grabbed == null or landed == null:
		return
	var before := target.focus
	target.focus = _bounds.clamp_focus(target.focus + (grabbed as Vector3) - (landed as Vector3))
	if immediate:
		current.focus = _bounds.clamp_focus(current.focus + target.focus - before)
		_apply()


## Moves the focus by `offset` world units along the screen's right (x) and up (y) directions on the ground.
func pan_view(offset: Vector2) -> void:
	var step := Basis(Vector3.UP, target.yaw) * Vector3(offset.x, 0.0, -offset.y)
	target.focus = _bounds.clamp_focus(target.focus + step)


## Jumps to the target (no easing).
func snap() -> void:
	current = target.copy()
	_apply()


## Eases the current pose toward the target, frame-rate independent.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var weight := 1.0 if profile.smoothing <= 0.0 else 1.0 - exp(-profile.smoothing * delta)
	current = current.approached(target, weight)
	if current.is_near(target):
		current = target.copy()
	_apply()


func current_distance() -> float:
	return CameraMath.distance_at(current.zoom, profile.min_distance, _max_distance)


func min_distance() -> float:
	return profile.min_distance


func max_distance() -> float:
	return _max_distance


func viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _ground_under(pose: CameraPose, screen_pos: Vector2) -> Variant:
	var xform := CameraMath.transform_for(pose, profile, _max_distance)
	return CameraMath.ground_under(xform, profile.fov_degrees, viewport_size(), screen_pos)


func _apply() -> void:
	camera.global_transform = CameraMath.transform_for(current, profile, _max_distance)
