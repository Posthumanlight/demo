class_name BattleTriggers
extends RefCounted
## The trigger rules of one battle (BattleState.triggers), as TriggerRuleSpec data
## (docs/design/conditions-and-events.md §4.6). Behaviour lives in the kinds registered on BattleServices
## (TriggerRuleKinds); this holds only what to build, so it serializes with the battle.
## Add rules through TriggerRuleKinds.install, which validates the kind first.

const VERSION := 1

var _specs: Array[TriggerRuleSpec] = []
var _next_sequence := 0


## Appends `spec`, giving it the next sequence number. Use TriggerRuleKinds.install from game code.
func add(spec: TriggerRuleSpec) -> void:
	spec.sequence = _next_sequence
	_next_sequence += 1
	_specs.append(spec)


## Removes the rule with this id; false if there was none.
func remove(id: StringName) -> bool:
	for i in _specs.size():
		if _specs[i].id == id:
			_specs.remove_at(i)
			return true
	return false


## Every rule, in sequence order.
func specs() -> Array[TriggerRuleSpec]:
	return _specs.duplicate()


func is_empty() -> bool:
	return _specs.is_empty()


func to_dict() -> Dictionary:
	var items := []
	for spec in _specs:
		items.append(spec.to_dict())
	return {"v": VERSION, "next_seq": _next_sequence, "rules": items}


## Restores the rule list (sequences kept). Check the kinds with TriggerRuleKinds.validate_all.
static func from_dict(d: Dictionary) -> SimResult:
	if int(d.get("v", -1)) != VERSION:
		return SimResult.fail(PackedStringArray(["trigger rules have version %s, expected %d" % [d.get("v"), VERSION]]))
	var out := BattleTriggers.new()
	for item: Dictionary in d.get("rules", []):
		out._specs.append(TriggerRuleSpec.from_dict(item))
	out._next_sequence = int(d.get("next_seq", out._specs.size()))
	return SimResult.ok(out)
