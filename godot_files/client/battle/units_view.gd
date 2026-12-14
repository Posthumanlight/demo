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
const PULSE_SECONDS := 0.35

var _state: BattleState
var _palette: SidePalette
var _nodes: Dictionary[int, Node3D] = {}
var _labels: Dictionary[int, Label3D] = {}
var _names: Dictionary[int, String] = {}
var _sizes: Dictionary[int, int] = {}
var _offsets: Dictionary[int, Vector3] = {}


func build(state: BattleState, palette: SidePalette) -> void:
	_state = state
	_palette = palette
	for child in get_children():
		child.queue_free()
	_nodes.clear()
	_labels.clear()
	for unit in state.sorted_units():
		add_unit(unit, palette.color_for(unit.side))


## Creates the view of a unit at `anchor` with `count` creatures (default: the unit's own; a revived stack
## passes its event's values).
func add_unit(unit: BattleUnit, color: Color, anchor := Reachability.NO_ANCHOR, count := -1) -> void:
	var node := _make_unit(unit, color, unit.health.count if count < 0 else count)
	_nodes[unit.id] = node
	_sizes[unit.id] = unit.size()
	node.position = _position_for(unit.id, unit.anchor if anchor == Reachability.NO_ANCHOR else anchor)
	add_child(node)


## Connects this view's animations to the events they play.
func register_animations(player: BattleEventPlayer) -> void:
	player.register(UnitMovedEvent.TYPE, play_move) \
		.register(AttackEvent.TYPE, play_attack) \
		.register(DamageDealtEvent.TYPE, play_damage) \
		.register(UnitHealthChangedEvent.TYPE, apply_health) \
		.register(UnitDiedEvent.TYPE, play_death) \
		.register(UnitRevivedEvent.TYPE, play_revive) \
		.register(AbilityUsedEvent.TYPE, play_ability_used)
	# ExtraTurnGrantedEvent has no animation: the HUD's turn list shows the extra turn.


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


## A destroyed stack came back: its view is built again at the event's anchor with the event's count. The
## battle state is read only for the stack's static data (type, side, size), from the unit or its corpse.
func play_revive(event: UnitRevivedEvent) -> void:
	if _state == null or _nodes.has(event.unit_id):
		return
	var unit := _state.unit(event.unit_id)
	if unit == null:
		unit = _state.corpse(event.unit_id)
	if unit == null:
		return
	add_unit(unit, _palette.color_for(unit.side), event.anchor, event.count)
	var node: Node3D = _nodes[event.unit_id]
	node.scale = Vector3(1.0, 0.05, 1.0)
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector3.ONE, DEATH_SECONDS)
	await tween.finished


## A short flash over the cells an ability covered.
func play_ability_used(event: AbilityUsedEvent) -> void:
	if event.area_cells.is_empty():
		return
	for cell in event.area_cells:
		var flash := MeshInstance3D.new()
		var mesh := PlaneMesh.new()
		mesh.size = Vector2.ONE * BoardCoords.CELL_SIZE * 0.92
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.75, 0.35, 1.0, 0.8)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material = material
		flash.mesh = mesh
		add_child(flash)
		flash.position = BoardCoords.cell_center(cell) + Vector3(0.0, 0.05, 0.0)
		var tween := create_tween()
		tween.tween_property(material, "albedo_color:a", 0.0, PULSE_SECONDS)
		tween.tween_callback(flash.queue_free)
	await get_tree().create_timer(PULSE_SECONDS * 0.6).timeout


func _position_for(unit_id: int, anchor: Vector2i) -> Vector3:
	return BoardCoords.footprint_center(anchor, _sizes[unit_id]) + _offsets[unit_id]


func _label_text(unit_id: int, count: int) -> String:
	return "%s x%d\n#%d" % [_names[unit_id], count, unit_id]


func _make_unit(unit: BattleUnit, color: Color, count: int) -> Node3D:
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
	label.text = _label_text(unit.id, count)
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
