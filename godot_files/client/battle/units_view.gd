class_name UnitsView
extends Node3D
## Placeholder unit visuals (coloured blocks + name labels) and their animations.
## Driven only by sim state at build time and by events afterwards (see register_animations).
## Meshy .glb models will replace the blocks via a unit-id -> scene mapping.

const STEP_SECONDS := 0.12
const FLYING_LIFT := 0.6
const LUNGE_SECONDS := 0.14
const LUNGE_SHARE := 0.35
const SHOT_SECONDS := 0.18
const POPUP_SECONDS := 0.8
const DEATH_SECONDS := 0.35

var _nodes: Dictionary[int, Node3D] = {}
var _labels: Dictionary[int, Label3D] = {}
var _names: Dictionary[int, String] = {}
var _sizes: Dictionary[int, int] = {}
var _offsets: Dictionary[int, Vector3] = {}


func build(state: BattleState, palette: SidePalette) -> void:
	for child in get_children():
		child.queue_free()
	_nodes.clear()
	_labels.clear()
	for unit in state.sorted_units():
		var node := _make_unit(unit, palette.color_for(unit.side))
		_nodes[unit.id] = node
		_sizes[unit.id] = unit.size()
		node.position = _position_for(unit.id, unit.anchor)
		add_child(node)


## Connects this view's animations to the events they play.
func register_animations(player: BattleEventPlayer) -> void:
	player.register(UnitMovedEvent.TYPE, play_move) \
		.register(AttackEvent.TYPE, play_attack) \
		.register(DamageDealtEvent.TYPE, play_damage) \
		.register(UnitHealthChangedEvent.TYPE, apply_health) \
		.register(UnitDiedEvent.TYPE, play_death)


func has_unit(unit_id: int) -> bool:
	return _nodes.has(unit_id)


## Animates a UnitMovedEvent step by step.
func play_move(event: UnitMovedEvent) -> void:
	var node: Node3D = _nodes.get(event.unit_id)
	if node == null:
		return
	var tween := create_tween()
	var previous := event.from
	for anchor in event.path:
		var seconds := STEP_SECONDS * (1.4 if GridMath.is_diagonal(anchor - previous) else 1.0)
		tween.tween_property(node, "position", _position_for(event.unit_id, anchor), seconds)
		previous = anchor
	await tween.finished


## Melee: the attacker lunges toward the target and back. Ranged: a shot flies to the target.
func play_attack(event: AttackEvent) -> void:
	var attacker: Node3D = _nodes.get(event.attacker_id)
	var target: Node3D = _nodes.get(event.target_id)
	if attacker == null or target == null:
		return
	if event.is_melee:
		var home := attacker.position
		var tween := create_tween()
		tween.tween_property(attacker, "position", home.lerp(target.position, LUNGE_SHARE), LUNGE_SECONDS)
		tween.tween_property(attacker, "position", home, LUNGE_SECONDS)
		await tween.finished
	else:
		var shot := _make_shot()
		add_child(shot)
		shot.position = attacker.position
		var tween := create_tween()
		tween.tween_property(shot, "position", target.position, SHOT_SECONDS)
		await tween.finished
		shot.queue_free()


## A floating damage number over the target ("CRIT" on critical hits). Doesn't wait for it to fade.
func play_damage(event: DamageDealtEvent) -> void:
	var target: Node3D = _nodes.get(event.target_id)
	if target == null:
		return
	var popup := Label3D.new()
	popup.text = ("CRIT -%d" if event.critical else "-%d") % event.amount
	popup.modulate = Color(1.0, 0.85, 0.2) if event.critical else Color(1.0, 0.35, 0.3)
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.font_size = 56
	popup.outline_size = 12
	popup.pixel_size = 0.006
	add_child(popup)
	popup.position = target.position + Vector3(0.0, 1.2, 0.0)
	var tween := create_tween()
	tween.tween_property(popup, "position", popup.position + Vector3(0.0, 0.8, 0.0), POPUP_SECONDS)
	tween.parallel().tween_property(popup, "modulate:a", 0.0, POPUP_SECONDS)
	tween.tween_callback(popup.queue_free)
	await get_tree().create_timer(POPUP_SECONDS * 0.4).timeout


func apply_health(event: UnitHealthChangedEvent) -> void:
	var label: Label3D = _labels.get(event.unit_id)
	if label != null:
		label.text = _label_text(event.unit_id, event.count)


func play_death(event: UnitDiedEvent) -> void:
	var node: Node3D = _nodes.get(event.unit_id)
	if node == null:
		return
	_nodes.erase(event.unit_id)
	_labels.erase(event.unit_id)
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector3(1.0, 0.05, 1.0), DEATH_SECONDS)
	await tween.finished
	node.queue_free()


func _position_for(unit_id: int, anchor: Vector2i) -> Vector3:
	return BoardCoords.footprint_center(anchor, _sizes[unit_id]) + _offsets[unit_id]


func _label_text(unit_id: int, count: int) -> String:
	return "%s x%d\n#%d" % [_names[unit_id], count, unit_id]


func _make_unit(unit: BattleUnit, color: Color) -> Node3D:
	var size := unit.size()
	var body_height := 0.45 + 0.25 * size
	var lift := FLYING_LIFT if unit.movement_mode() == UnitDef.MODE_FLYING else 0.0
	_offsets[unit.id] = Vector3(0.0, body_height * 0.5 + lift, 0.0)
	_names[unit.id] = unit.display_name()

	var root := Node3D.new()
	root.name = "Unit_%d" % unit.id
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var width := size * BoardCoords.CELL_SIZE * 0.7
	mesh.size = Vector3(width, body_height, width)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	body.mesh = mesh
	root.add_child(body)

	var label := Label3D.new()
	label.text = _label_text(unit.id, unit.health.count)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	label.position = Vector3(0.0, body_height * 0.5 + 0.35, 0.0)
	root.add_child(label)
	_labels[unit.id] = label
	return root


func _make_shot() -> MeshInstance3D:
	var shot := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.9, 0.4)
	mesh.material = material
	shot.mesh = mesh
	return shot
