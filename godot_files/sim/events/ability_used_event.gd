class_name AbilityUsedEvent
extends BattleEvent
## An actor used an active ability (conditions-and-events.md §3 `ability_used`, abilities.md §3.1). Announced
## after the costs are paid and before the operations' own events. `affected_ids` are in resolution order
## (distance from the area's origin, then id); `area_cells` are the cells the ability covered.

const TYPE := &"ability_used"

var actor_id: int
var ability_id: StringName
var target: AbilityTarget
var affected_ids: Array[int] = []
var area_cells: Array[Vector2i] = []


func _init(p_actor_id: int, p_ability_id: StringName, p_target: AbilityTarget, p_affected_ids: Array[int],
		p_area_cells: Array[Vector2i]) -> void:
	actor_id = p_actor_id
	ability_id = p_ability_id
	target = p_target
	affected_ids = p_affected_ids.duplicate()
	area_cells = p_area_cells.duplicate()


static func from_dict(d: Dictionary) -> AbilityUsedEvent:
	var ids: Array[int] = []
	for id in d["affected"]:
		ids.append(int(id))
	var t: AbilityTarget = null
	if d.get("target") is Dictionary:
		t = AbilityTarget.from_dict(d["target"])
	return new(int(d["actor"]), StringName(str(d["ability"])), t, ids, SimCodec.decode_path(d["cells"]))


func event_type() -> StringName:
	return TYPE


func source_unit_id() -> int:
	return actor_id


## The aimed unit, or NO_UNIT for a cell target.
func target_unit_id() -> int:
	return target.unit_id if target != null and target.is_unit() else NO_UNIT


func _payload() -> Dictionary:
	return {
		"actor": actor_id,
		"ability": String(ability_id),
		"target": target.to_dict() if target else {},
		"affected": affected_ids.duplicate(),
		"cells": SimCodec.encode_path(area_cells),
	}
