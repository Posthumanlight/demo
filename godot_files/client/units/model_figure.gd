class_name ModelFigure
extends UnitFigure
## An animated model (a UnitVisualDef's scene) scaled to the visual's height. Plays clips through
## ClipResolver; one-shot clips return to idle, `loop` specs repeat, and death holds its last pose for good.

var _def: UnitVisualDef
var _player: AnimationPlayer
var _available := PackedStringArray()
var _current: ClipSpec
var _dead := false
var _model_height := 0.0
var _body_radius := 0.0
## Model units -> board metres.
var _scale := 1.0


static func create(def: UnitVisualDef) -> ModelFigure:
	var figure := new()
	figure.name = "ModelFigure"
	figure._def = def
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	figure.add_child(pivot)
	var model: Node3D = def.scene.instantiate()
	pivot.add_child(model)
	var body := _measure_body(model)
	var scale_factor := fit_scale(body.size.y, def.height)
	pivot.scale = Vector3.ONE * scale_factor
	pivot.rotation.y = deg_to_rad(def.yaw_degrees)
	figure._scale = scale_factor
	figure._model_height = body.size.y * scale_factor
	figure._body_radius = minf(body.size.x, body.size.z) * 0.5 * scale_factor
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		figure._player = players[0]
		figure._available = figure._player.get_animation_list()
		figure._player.animation_finished.connect(figure._on_animation_finished)
	return figure


## Uniform scale that makes a model `model_height` tall reach `target_height` (1.0 for a flat model).
static func fit_scale(model_height: float, target_height: float) -> float:
	return 1.0 if model_height <= 0.0 else target_height / model_height


func _ready() -> void:
	play(UnitAction.IDLE)


func play(action: StringName) -> FigureTiming:
	if _dead or _player == null:
		return FigureTiming.none()
	var spec := ClipResolver.resolve(_def, action, _available)
	if spec == null:
		return FigureTiming.none()
	_start(spec)
	if action == UnitAction.DEATH:
		_dead = true
	var seconds := spec.played_seconds(_player.get_animation(spec.clip).length)
	var timing := FigureTiming.new(seconds, seconds * spec.impact, seconds * spec.wait)
	timing.reach = spec.reach * _scale
	if spec.lunge_in >= 0.0 and spec.lunge_out >= 0.0:
		timing.lunge_in = seconds * spec.lunge_in
		timing.lunge_out = seconds * spec.lunge_out
	return timing


func set_moving(moving: bool) -> void:
	play(UnitAction.MOVE if moving else UnitAction.IDLE)


func top_height() -> float:
	return _def.height


## The model's height on the board after scaling (its body bounds).
func model_height() -> float:
	return _model_height


## Half the smaller horizontal side of the body bounds, on the board (spread arms don't count).
func body_radius() -> float:
	return _body_radius


func _start(spec: ClipSpec) -> void:
	_current = spec
	var length := _player.get_animation(spec.clip).length
	_player.play_section(spec.clip, spec.from_seconds, spec.end_seconds(length), -1, spec.speed)


func _on_animation_finished(_clip: StringName) -> void:
	if _dead or _current == null:
		return
	if _current.loop:
		_start(_current)
	else:
		play(UnitAction.IDLE)


## Union of the body's mesh bounds, in the model root's space. Meshes on a bone attachment (weapons, props) are not
## part of the body.
static func _measure_body(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if _on_bone_attachment(mesh_instance, model):
			continue
		var box := _transform_to(mesh_instance, model) * mesh_instance.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


static func _on_bone_attachment(node: Node, root: Node) -> bool:
	var current := node.get_parent()
	while current != null and current != root:
		if current is BoneAttachment3D:
			return true
		current = current.get_parent()
	return false


static func _transform_to(node: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result
