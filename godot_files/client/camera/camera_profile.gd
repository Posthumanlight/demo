class_name CameraProfile
extends Resource
## Tuning of a camera rig (docs/design/camera.md). Data, one .tres per screen (battle now, adventure map later).

## Vertical field of view, in degrees.
@export var fov_degrees := 45.0
## Nothing closer to the camera is drawn. Higher values keep flat layers apart at a distance.
@export var near_plane := 0.05
## Camera distance from its focus when fully zoomed in (zoom 0), in world units.
@export var min_distance := 4.0
## Pitch (degrees below the horizon) fully zoomed out (zoom 1) and fully zoomed in (zoom 0).
@export var pitch_far_degrees := 55.0
@export var pitch_near_degrees := 35.0
## Extra room around the framed area when fully zoomed out.
@export var fit_margin := 1.15
## One wheel notch or zoom key press, in normalised zoom (0..1).
@export var zoom_step := 0.08
## Keyboard pan speed, in current camera distances per second (constant speed on screen at any zoom).
@export var key_pan_speed := 0.8
## How fast the camera eases toward its target, per second. 0 or less = immediate.
@export var smoothing := 12.0
## How far (world units) the focus may leave the framed area.
@export var bounds_margin := 1.0
