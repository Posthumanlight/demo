class_name VfxPiece
extends Node3D
## The root of every VFX piece scene (docs/design/vfx.md): one phase of an effect (a flare, a flying core, a
## burst). It owns its lifecycle: tint, one-shot hold, stop and self-free, all on tweens bound to itself, so a
## piece freed with its host (a rebuilt board) leaves nothing behind. Battle-agnostic.
##
## Stopping turns every continuous CPUParticles3D below it off (live particles finish; one-shot emitters are left
## to finish their emission, which fading outlasts), hides `hide_on_stop`, fades the
## albedo alpha of `fade_on_stop` and frees the piece `fade_seconds` later. Tint and fade targets use their
## `material_override` (a BaseMaterial3D), duplicated per instance.

const OWN_MATERIAL_META := &"vfx_own_material"

## Seconds at full intensity before a one-shot piece (play_once) stops.
@export var hold_seconds: float = 0.0
## Seconds from stop to free. At least the longest particle lifetime, so no live particle is cut off.
@export var fade_seconds: float = 0.3
## Nodes coloured by apply_tint (CPUParticles3D colour, or a material's albedo).
@export var tint_targets: Array[NodePath] = []
@export var hide_on_stop: Array[NodePath] = []
@export var fade_on_stop: Array[NodePath] = []

var _stopped := false


func apply_tint(color: Color) -> void:
	for path in tint_targets:
		var node := get_node_or_null(path)
		if node is CPUParticles3D:
			(node as CPUParticles3D).color = color
		elif node is GeometryInstance3D:
			var material := _own_material(node)
			if material != null:
				material.albedo_color = color


## Plays as a one-shot: stops after `hold_seconds`.
func play_once() -> void:
	if hold_seconds <= 0.0:
		stop()
		return
	create_tween().tween_callback(stop).set_delay(hold_seconds)


func stop() -> void:
	if _stopped:
		return
	_stopped = true
	for particles: CPUParticles3D in find_children("*", "CPUParticles3D", true, false):
		if not particles.one_shot:  # stopping a one-shot drops the particles it has not emitted yet
			particles.emitting = false
	for path in hide_on_stop:
		var hidden := get_node_or_null(path) as Node3D
		if hidden != null:
			hidden.visible = false
	if not is_inside_tree() or fade_seconds <= 0.0:
		queue_free()
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_interval(fade_seconds)
	for path in fade_on_stop:
		var material := _own_material(get_node_or_null(path))
		if material != null:
			tween.tween_property(material, "albedo_color:a", 0.0, fade_seconds)
	tween.chain().tween_callback(queue_free)


func is_stopped() -> bool:
	return _stopped


## The node's material_override, made unique to this instance on first use (instances of one scene share it).
func _own_material(node: Node) -> BaseMaterial3D:
	var geometry := node as GeometryInstance3D
	if geometry == null or not (geometry.material_override is BaseMaterial3D):
		return null
	if not geometry.has_meta(OWN_MATERIAL_META):
		geometry.material_override = geometry.material_override.duplicate()
		geometry.set_meta(OWN_MATERIAL_META, true)
	return geometry.material_override as BaseMaterial3D
