class_name AbilityAnimation
extends EventAnimation
## AbilityUsedEvent: a caster on the board turns to its target and plays its cast; then the covered cells
## flash. Commanders (off the board) only get the flash.

const PULSE_SECONDS := 0.35
const PULSE_WAIT_SHARE := 0.6
const FLASH_COLOR := Color(0.75, 0.35, 1.0, 0.8)


func event_type() -> StringName:
	return AbilityUsedEvent.TYPE


func play(event: BattleEvent) -> void:
	var used := event as AbilityUsedEvent
	var caster := stage.view(used.actor_id)
	if caster != null:
		caster.face(_aim_point(used.target))
		var timing := caster.figure().play(UnitAction.CAST)
		if timing.impact > 0.0:
			await stage.wait(timing.impact)
	if used.area_cells.is_empty():
		return
	for cell in used.area_cells:
		_flash(cell)
	await stage.wait(PULSE_SECONDS * PULSE_WAIT_SHARE)


func _aim_point(target: AbilityTarget) -> Vector3:
	if target != null and target.is_unit() and stage.has_unit(target.unit_id):
		return stage.view(target.unit_id).position
	return BoardCoords.cell_center(target.cell) if target != null else Vector3.ZERO


func _flash(cell: Vector2i) -> void:
	var flash := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * BoardCoords.CELL_SIZE * 0.92
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = FLASH_COLOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	flash.mesh = mesh
	stage.spawn(flash)
	flash.position = BoardCoords.cell_center(cell) + Vector3(0.0, 0.05, 0.0)
	var tween := stage.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, PULSE_SECONDS)
	tween.tween_callback(flash.queue_free)
