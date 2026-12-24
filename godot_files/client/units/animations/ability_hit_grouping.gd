class_name AbilityHitGrouping
extends EventGrouping
## The hits of an ability whose visual says they land together (AbilityVisualDef.hits_together): one lane per
## target with everything that happens to it (damage, new count, death). Only the ability's own hits, which follow
## its ability_used directly: what they set off (depth > 0) plays afterwards.

var _vfx: BattleVfx


func _init(vfx: BattleVfx) -> void:
	_vfx = vfx


func lanes(events: Array, index: int) -> Array:
	var used := events[index - 1] as AbilityUsedEvent if index > 0 else null
	if used == null:
		return []
	var visual := _vfx.ability_visual(used.ability_id)
	if visual == null or not visual.hits_together:
		return []
	var lane_of: Dictionary[int, Array] = {}
	for i in range(index, events.size()):
		var event: BattleEvent = events[i]
		var id := _hit_unit(event)
		if event.depth > 0 or not used.affected_ids.has(id):
			break
		if not lane_of.has(id):
			lane_of[id] = []
		lane_of[id].append(event)
	return lane_of.values()


## The unit a hit's event is about, or NO_UNIT for any other event.
static func _hit_unit(event: BattleEvent) -> int:
	if event is DamageDealtEvent:
		return (event as DamageDealtEvent).target_id
	if event is UnitHealthChangedEvent:
		return (event as UnitHealthChangedEvent).unit_id
	if event is UnitDiedEvent:
		return (event as UnitDiedEvent).unit_id
	return BattleEvent.NO_UNIT
