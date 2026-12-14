class_name DestroyUnitTypeObjective
extends ObjectiveDef
## Secondary "Destroy an enemy {unit_type}" (objectives-and-victory.md §3.3): completed when the mission's side
## gets the kill credit (ObjectiveContext.credited_victim) for a hostile stack whose type id is exactly
## `unit_type`; a variant (a type with this one as parent) doesn't count. The one documented exception to the
## tags-only rule: the objective names a type as content identity. Dealt for the exact type of every living
## hostile stack, by type id; impossible once no living hostile stack of the type is left.


static func create(p_id: StringName, p_display_name: String, p_vp: int) -> DestroyUnitTypeObjective:
	var o := new()
	o.id = p_id
	o.display_name = p_display_name
	o.category = Category.SECONDARY
	o.vp = p_vp
	return o


func reacts_to() -> Array[StringName]:
	return [UnitDiedEvent.TYPE]


func on_event(ctx: RefCounted, mission: RefCounted, event: BattleEvent) -> int:
	if not event is UnitDiedEvent:
		return 0
	var m := mission as Mission
	var victim := (ctx as ObjectiveContext).credited_victim(event as UnitDiedEvent, m.side)
	return vp if victim != null and victim.type.id == _unit_type(m) else 0


func candidates(ctx: RefCounted, side: int) -> Array[Dictionary]:
	var ids: Dictionary[String, bool] = {}
	for unit in (ctx as ObjectiveContext).hostile_units(side):
		ids[String(unit.type.id)] = true
	var sorted: Array[String] = []
	sorted.assign(ids.keys())
	sorted.sort()
	var out: Array[Dictionary] = []
	for type_id in sorted:
		out.append({"unit_type": type_id})
	return out


func is_possible(ctx: RefCounted, mission: RefCounted) -> bool:
	var m := mission as Mission
	var type_id := _unit_type(m)
	for unit in (ctx as ObjectiveContext).hostile_units(m.side):
		if unit.type.id == type_id:
			return true
	return false


static func _unit_type(mission: Mission) -> StringName:
	return StringName(String(mission.params.get("unit_type", "")))
