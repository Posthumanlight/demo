class_name UnitStatsChangedEvent
extends BattleEvent
## A unit's effective (unconditional) stats changed. Parallel arrays: stats[i] went from
## old_values[i] to new_values[i].

const TYPE := &"unit_stats_changed"

var unit_id: int
var stats: Array[StringName] = []
var old_values := PackedInt32Array()
var new_values := PackedInt32Array()


func _init(p_unit_id: int, p_stats: Array[StringName], p_old: PackedInt32Array, p_new: PackedInt32Array) -> void:
	unit_id = p_unit_id
	stats = p_stats.duplicate()
	old_values = p_old
	new_values = p_new


static func from_dict(d: Dictionary) -> UnitStatsChangedEvent:
	var ids: Array[StringName] = []
	var old := PackedInt32Array()
	var new_vals := PackedInt32Array()
	for change: Array in d["changes"]:
		ids.append(StringName(change[0]))
		old.append(int(change[1]))
		new_vals.append(int(change[2]))
	return UnitStatsChangedEvent.new(int(d["unit"]), ids, old, new_vals)


func event_type() -> StringName:
	return TYPE


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	var changes := []
	for i in stats.size():
		changes.append([String(stats[i]), old_values[i], new_values[i]])
	return {"unit": unit_id, "changes": changes}
