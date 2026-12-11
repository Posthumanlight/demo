class_name TraceEntry
extends RefCounted
## One step of a traced computation: what changed the value, by how much, from which source.
## Steps used so far (docs/design/attacks-and-damage.md §4.5):
##   stat pipeline: base, add, percent, multiply, set, clamp
##   damage:        ability_percent, crit, defence, taken, hook, cancel, minimum

var step: StringName
## The stat the entry belongs to (stat pipeline entries), else empty.
var stat: StringName
## Who caused it: a modifier source ("ability:anti_infantry"), a hook id, or empty for rule steps.
var source: StringName
## The step's own parameter: the modifier value, the count, the defence D, a percentage...
var value: int
var before: int
var after: int


func _init(p_step: StringName, p_stat: StringName, p_source: StringName, p_value: int, p_before: int,
		p_after: int) -> void:
	step = p_step
	stat = p_stat
	source = p_source
	value = p_value
	before = p_before
	after = p_after


func to_dict() -> Dictionary:
	return {"step": String(step), "stat": String(stat), "source": String(source), "value": value,
		"before": before, "after": after}


static func from_dict(d: Dictionary) -> TraceEntry:
	return TraceEntry.new(StringName(d["step"]), StringName(d["stat"]), StringName(d["source"]), int(d["value"]),
		int(d["before"]), int(d["after"]))
