class_name VfxPlayer
extends RefCounted
## Plays VfxDefs on a host Node3D (docs/design/vfx.md): the one place that spawns, positions, moves and retires
## VFX pieces. Points are in the host's space. Battle-agnostic: callers pass points and a tint.
## Pieces face their destination with their +Z (Basis.looking_at, model front), like unit figures.

var _host: Node3D


func _init(host: Node3D) -> void:
	_host = host


## Adds a piece of `scene` at `at`, facing `toward`, tinted. Null scene or a gone host: null.
func spawn(scene: PackedScene, at: Vector3, toward: Vector3, tint: Color) -> VfxPiece:
	if scene == null or not _alive():
		return null
	var root := scene.instantiate()
	var piece := root as VfxPiece
	if piece == null:
		push_error("VFX scene '%s': root is not a VfxPiece" % scene.resource_path)
		root.free()
		return null
	piece.position = at
	_face(piece, toward - at)
	_host.add_child(piece, true)  # readable names (Cell, Cell2): pieces stay identifiable in the scene tree
	piece.apply_tint(tint)
	return piece


## A one-shot piece: spawned, then stops itself after its hold.
func play_once(scene: PackedScene, at: Vector3, toward: Vector3, tint: Color) -> VfxPiece:
	var piece := spawn(scene, at, toward, tint)
	if piece != null:
		piece.play_once()
	return piece


## Coroutine: launch at `from` (moved `muzzle_forward` toward `to`), travel to `to`, then the beam from one to the
## other and the impact. Returns on arrival plus the impact hold; beams and fades finish on their own.
func play_shot(def: VfxDef, from: Vector3, to: Vector3, tint: Color) -> void:
	var start := from + (to - from).normalized() * def.muzzle_forward
	play_once(def.launch, start, to, tint)
	if def.launch_lead_seconds > 0.0:
		await _wait(def.launch_lead_seconds)
	if def.has_travel():
		await _travel(def, start, to, tint)
	_lay_beam(def, start, to, tint)
	await play_impact(def, to, to + (to - start), tint)


## Coroutine: the impact phase at `at`, then its hold.
func play_impact(def: VfxDef, at: Vector3, toward: Vector3, tint: Color) -> void:
	play_once(def.impact, at, toward, tint)
	if def.impact_hold_seconds > 0.0:
		await _wait(def.impact_hold_seconds)


func _lay_beam(def: VfxDef, start: Vector3, to: Vector3, tint: Color) -> void:
	var piece := spawn(def.beam, start, to, tint)
	if piece == null:
		return
	var beam := piece as VfxBeam
	if beam == null:
		push_error("VFX '%s': the beam scene's root is not a VfxBeam" % def.id)
		piece.free()
		return
	beam.stretch(start.distance_to(to))
	beam.play_once()


func _travel(def: VfxDef, start: Vector3, to: Vector3, tint: Color) -> void:
	var piece := spawn(def.travel, start, to, tint)
	if piece == null:
		return
	var trajectory := def.trajectory_or_default()
	var seconds := def.travel_seconds(start.distance_to(to))
	# The motion tween is bound to the piece (it dies with it); the wait is a tree timer, so this always resumes.
	piece.create_tween().tween_method(
		func(t: float) -> void:
			piece.position = trajectory.position_at(start, to, t)
			_face(piece, trajectory.facing_at(start, to, t)),
		0.0, 1.0, seconds)
	await _wait(seconds)
	if is_instance_valid(piece):
		piece.position = to
		piece.stop()


## A signal that fires after `seconds`, or at once (next frame) when the host is gone.
func _wait(seconds: float) -> Signal:
	if not _alive():
		return Engine.get_main_loop().process_frame
	return _host.get_tree().create_timer(seconds).timeout


func _alive() -> bool:
	return is_instance_valid(_host) and _host.is_inside_tree()


static func _face(piece: Node3D, direction: Vector3) -> void:
	if direction.length() < 0.0001:
		return
	var up := Vector3.UP if absf(direction.normalized().dot(Vector3.UP)) < 0.999 else Vector3.FORWARD
	piece.basis = Basis.looking_at(direction, up, true)
