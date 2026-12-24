class_name AbilityAnimation
extends EventAnimation
## AbilityUsedEvent: a caster on the board turns to the aim point and plays its cast; at the clip's impact the
## ability's VFX (AbilityVisualDef.vfx) flies from the caster to the aim point (a commander, off the board, gets
## only the impact there); a visual with `to_area_end` reaches to the end of the covered line instead. Then every
## covered cell plays the visual's cell piece. Abilities without a visual of their own use the default
## (BattleVfxDefaults: a cell flash).

## Height above the ground of a cell aim point and of the cell pieces.
const AIM_LIFT := 0.3
const CELL_LIFT := 0.05

var vfx: BattleVfx


func _init(p_stage: UnitsView, p_vfx: BattleVfx) -> void:
	super(p_stage)
	vfx = p_vfx


func event_type() -> StringName:
	return AbilityUsedEvent.TYPE


func play(event: BattleEvent) -> void:
	var used := event as AbilityUsedEvent
	var visual := vfx.ability_visual(used.ability_id)
	var caster := stage.view(used.actor_id)
	var aim := _aim_point(used.target)
	var tint := stage.vfx_tint(used.actor_id)
	if caster != null:
		caster.face(aim)
		var timing := caster.figure().play(UnitAction.CAST)
		if timing.impact > 0.0:
			await stage.wait(timing.impact)
	if visual == null:
		return
	if visual.vfx != null:
		if caster != null:
			var from := chest(caster)
			var to := _area_end(from, aim, used.area_cells) if visual.to_area_end else aim
			await vfx.player.play_shot(visual.vfx, from, to, tint)
		else:
			await vfx.player.play_impact(visual.vfx, aim, aim, tint)
	if used.area_cells.is_empty() or visual.cell_piece == null:
		return
	for cell in used.area_cells:
		var at := BoardCoords.cell_center(cell) + Vector3(0.0, CELL_LIFT, 0.0)
		vfx.player.play_once(visual.cell_piece, at, at, tint)
	await stage.wait(visual.cell_hold_seconds)


## At the height of `from`, straight toward `aim` as far as the far edge of the last covered cell; with nothing
## covered (a wall right in front), to the edge of the caster's own cell.
static func _area_end(from: Vector3, aim: Vector3, cells: Array[Vector2i]) -> Vector3:
	var direction := Vector3(aim.x - from.x, 0.0, aim.z - from.z).normalized()
	var reach := 0.0
	if not cells.is_empty():
		reach = maxf(0.0, (BoardCoords.cell_center(cells.back()) - from).dot(direction))
	return from + direction * (reach + BoardCoords.CELL_SIZE * 0.5)


func _aim_point(target: AbilityTarget) -> Vector3:
	if target == null:
		return Vector3.ZERO
	if target.is_unit() and stage.has_unit(target.unit_id):
		return chest(stage.view(target.unit_id))
	return BoardCoords.cell_center(target.cell) + Vector3(0.0, AIM_LIFT, 0.0)
