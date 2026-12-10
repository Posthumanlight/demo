class_name DamageDealtEvent
extends BattleEvent
## Damage went through the pipeline (conditions-and-events.md §3 `damage_dealt`). The target's new
## health follows as unit_health_changed.

const TYPE := &"damage_dealt"
## source_id when the damage has no source unit.
const NO_SOURCE := 0

var source_id: int
var target_id: int
var amount: int
var critical: bool
var killed: int
var tags: Array[StringName] = []


func _init(p_source_id: int, p_target_id: int, p_amount: int, p_critical: bool, p_killed: int,
		p_tags: Array[StringName] = []) -> void:
	source_id = p_source_id
	target_id = p_target_id
	amount = p_amount
	critical = p_critical
	killed = p_killed
	tags = p_tags.duplicate()


static func from_dict(d: Dictionary) -> DamageDealtEvent:
	var tags: Array[StringName] = []
	for t: String in d["tags"]:
		tags.append(StringName(t))
	return DamageDealtEvent.new(int(d["source"]), int(d["target"]), int(d["amount"]), bool(d["critical"]),
		int(d["killed"]), tags)


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	var tag_names := []
	for t in tags:
		tag_names.append(String(t))
	return {"source": source_id, "target": target_id, "amount": amount, "critical": critical,
		"killed": killed, "tags": tag_names}
