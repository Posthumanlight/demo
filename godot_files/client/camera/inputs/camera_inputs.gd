class_name CameraInputs
extends RefCounted
## The default set of camera controls (docs/design/camera.md), installed on a CameraRig by the composition
## root. Kept out of CameraRig so the rig never references its inputs (acyclic script graph).


## Touch gestures first (they claim second fingers), then the wheel, the right-button drag, then keys.
## Untyped Array: see CameraRig.
static func create_default() -> Array:
	return [TouchGestureInput.new(), WheelZoomInput.new(), MouseDragPanInput.new(), KeyboardCameraInput.new()]
