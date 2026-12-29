class_name ModelFigure
extends UnitFigure
## An animated model (a UnitVisualDef's scene) scaled to the visual's height. Plays clips through
## ClipResolver; one-shot clips return to idle, `loop` specs repeat, and death holds its last pose for good.

## Clips fade into each other over this long instead of snapping (a target flinches from the pose it is in).
const BLEND_SECONDS := 0.08

var _def: UnitVisualDef
var _player: AnimationPlayer
var _available := PackedStringArray()
var _current: ClipSpec
var _dead := false
var _model_height := 0.0
var _body_radius := 0.0
## Model space (its root's) -> this figure's space: the visual's yaw and the scale to board metres.
var _pivot: Node3D
var _skeleton: Skeleton3D
## The skeleton's space -> this figure's space.
var _from_skeleton := Transform3D.IDENTITY
## Bone index of each hurt_body capsule; empty = use the bounds.
var _hurt_bones := PackedInt32Array()


static func create(def: UnitVisualDef) -> ModelFigure:
	var figure := new()
	figure.name = "ModelFigure"
	figure._def = def
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	figure.add_child(pivot)
	var model: Node3D = def.scene.instantiate()
	pivot.add_child(model)
	var body := measure_body(model)
	var scale_factor := fit_scale(body.size.y, def.height)
	pivot.scale = Vector3.ONE * scale_factor
	pivot.rotation.y = deg_to_rad(def.yaw_degrees)
	figure._pivot = pivot
	figure._model_height = body.size.y * scale_factor
	figure._body_radius = minf(body.size.x, body.size.z) * 0.5 * scale_factor
	figure._bind_hurt_body()
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		figure._player = players[0]
		figure._player.playback_default_blend_time = BLEND_SECONDS
		figure._available = figure._player.get_animation_list()
		figure._player.animation_finished.connect(figure._on_animation_finished)
	return figure


## Uniform scale that makes a model `model_height` tall reach `target_height` (1.0 for a flat model).
static func fit_scale(model_height: float, target_height: float) -> float:
	return 1.0 if model_height <= 0.0 else target_height / model_height


func _ready() -> void:
	play(UnitAction.IDLE)


func play(action: StringName, option := 0) -> FigureTiming:
	if _dead or _player == null:
		return FigureTiming.none()
	var specs := _specs(action)
	if specs.is_empty():
		return FigureTiming.none()
	var spec := specs[clampi(option, 0, specs.size() - 1)]
	_start(spec)
	if action == UnitAction.DEATH:
		_dead = true
	return _timing_of(spec)


func melee_options(action: StringName) -> Array[FigureTiming]:
	var options: Array[FigureTiming] = []
	if not _dead and _player != null:
		for spec in _specs(action):
			options.append(_timing_of(spec))
	return options


## The clips for `action` that the model has: the resolved one, then the melee attack's clips for longer steps.
func _specs(action: StringName) -> Array[ClipSpec]:
	var specs: Array[ClipSpec] = []
	var spec := ClipResolver.resolve(_def, action, _available)
	if spec == null:
		return specs
	specs.append(spec)
	if action == UnitAction.ATTACK_MELEE:
		for further in _def.attack_steps:
			if _available.has(String(further.clip)):
				specs.append(further)
	return specs


func _timing_of(spec: ClipSpec) -> FigureTiming:
	var seconds := spec.played_seconds(_player.get_animation(spec.clip).length)
	var timing := FigureTiming.new(seconds, seconds * spec.impact_share(), seconds * spec.wait)
	for strike in spec.strikes:
		timing.add_strike(seconds * strike.at, _pivot.transform * strike.base, _pivot.transform * strike.tip)
	if spec.lunge_in >= 0.0 and spec.lunge_out >= 0.0:
		timing.lunge_in = seconds * spec.lunge_in
		timing.lunge_out = seconds * spec.lunge_out
	timing.step = spec.step
	return timing


func set_moving(moving: bool) -> void:
	play(UnitAction.MOVE if moving else UnitAction.IDLE)


## In the first idle pose. Call it when the figure is in the tree.
func freeze() -> void:
	play(UnitAction.IDLE)
	if _player != null:
		_player.advance(0.0)
	process_mode = Node.PROCESS_MODE_DISABLED


func top_height() -> float:
	return _def.height


## The model's height on the board after scaling (its body bounds).
func model_height() -> float:
	return _model_height


## The visual's hit shapes on the current pose. Without them (or when the model lacks one of their bones): an upright
## capsule, half the smaller horizontal side of the body bounds wide (spread arms don't count).
func hit_volume() -> HitVolume:
	var volume := HitVolume.new()
	if _hurt_bones.is_empty():
		return volume.add(Vector3.ZERO, Vector3(0.0, _model_height, 0.0), _body_radius)
	var body := _def.hurt_body
	var to_board := _pivot.scale.x
	for i in _hurt_bones.size():
		var bone := _from_skeleton * _skeleton.get_bone_global_pose(_hurt_bones[i])
		volume.add(bone * body.from[i], bone * body.to[i], body.radii[i] * to_board)
	return volume


func _bind_hurt_body() -> void:
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if _def.hurt_body == null or skeletons.is_empty():
		return
	_skeleton = skeletons[0]
	_from_skeleton = _transform_to(_skeleton, self)
	for bone in _def.hurt_body.bones:
		var index := _skeleton.find_bone(bone)
		if index < 0:
			_hurt_bones.clear()
			return
		_hurt_bones.append(index)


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


## Union of the bounds of a model's meshes, in the space of its root. Meshes on a bone attachment (weapons, props) are not
## part of the body.
static func measure_body(model: Node3D) -> AABB:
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
