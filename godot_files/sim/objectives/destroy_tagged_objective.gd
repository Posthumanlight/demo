class_name DestroyTaggedObjective
extends ObjectiveDef
## Secondary "Destroy an enemy [{tag}]" (objectives-and-victory.md §3.3): completed when the mission's side gets
## the kill credit (ObjectiveContext.credited_victim) for a hostile stack with the tag (param `tag`). Dealt for
## each of candidate_tags, in listed order, that some living hostile stack has; impossible once none has it.

@export var candidate_tags: Array[StringName] = []


static func create(p_id: StringName, p_display_name: String, p_vp: int,
		p_candidate_tags: Array[StringName]) -> DestroyTaggedObjective:
	var o := new()
	o.id = p_id
	o.display_name = p_display_name
	o.category = Category.SECONDARY
	o.vp = p_vp
	o.candidate_tags = p_candidate_tags.duplicate()
	return o


func validate(tags: TagRegistry) -> PackedStringArray:
	var errors := super.validate(tags)
	if candidate_tags.is_empty():
		errors.append("objective '%s' has no candidate tags" % id)
	for tag in tags.unknown(candidate_tags):
		errors.append("objective '%s' uses unknown tag '%s'" % [id, tag])
	return errors


func reacts_to() -> Array[StringName]:
	return [UnitDiedEvent.TYPE]


func on_event(ctx: RefCounted, mission: RefCounted, event: BattleEvent) -> int:
	if not event is UnitDiedEvent:
		return 0
	var m := mission as Mission
	var victim := (ctx as ObjectiveContext).credited_victim(event as UnitDiedEvent, m.side)
	return vp if victim != null and victim.has_tag(_tag(m)) else 0


func candidates(ctx: RefCounted, side: int) -> Array[Dictionary]:
	var hostiles := (ctx as ObjectiveContext).hostile_units(side)
	var out: Array[Dictionary] = []
	for tag in candidate_tags:
		if _any_has_tag(hostiles, tag):
			out.append({"tag": String(tag)})
	return out


func is_possible(ctx: RefCounted, mission: RefCounted) -> bool:
	var m := mission as Mission
	return _any_has_tag((ctx as ObjectiveContext).hostile_units(m.side), _tag(m))


static func _any_has_tag(units: Array[BattleUnit], tag: StringName) -> bool:
	for unit in units:
		if unit.has_tag(tag):
			return true
	return false


static func _tag(mission: Mission) -> StringName:
	return StringName(String(mission.params.get("tag", "")))
