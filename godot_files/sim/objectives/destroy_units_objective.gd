class_name DestroyUnitsObjective
extends ObjectiveDef
## Primary: scores vp per hostile stack the side destroys (kill credit, objectives-and-victory.md §3), at once.


static func create(p_id: StringName, p_display_name: String, p_vp: int) -> DestroyUnitsObjective:
	var o := new()
	o.id = p_id
	o.display_name = p_display_name
	o.category = Category.PRIMARY
	o.vp = p_vp
	return o


func reacts_to() -> Array[StringName]:
	return [UnitDiedEvent.TYPE]


func on_event(ctx: RefCounted, mission: RefCounted, event: BattleEvent) -> int:
	if not event is UnitDiedEvent:
		return 0
	var credited := (ctx as ObjectiveContext).credited_victim(event as UnitDiedEvent, (mission as Mission).side)
	return vp if credited != null else 0
