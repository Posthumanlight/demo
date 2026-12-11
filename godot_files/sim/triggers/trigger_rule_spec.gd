class_name TriggerRuleSpec
extends RefCounted
## One trigger rule of a battle, as plain data (docs/design/conditions-and-events.md §4.6): what it is
## (`kind`, resolved by TriggerRuleKinds to listeners / hooks), who owns it and its parameters.
## Lives in BattleState.triggers, so snapshots and replays include it; JSON-safe via to_dict / from_dict.
## Depends on nothing but plain data, so BattleState can hold it without script cycles.

## Owner id for global rules (unit ids start at 1). TriggerRule.NO_OWNER is this value.
const NO_OWNER := 0

## Stable id: the `cause` of the events its rules produce and the source in damage traces.
var id: StringName
## The registered TriggerRuleKind that builds its rules.
var kind: StringName
## Owning unit id, or NO_OWNER for a global rule.
var owner_id: int = NO_OWNER
## Kind-specific parameters; JSON-safe values only.
var params: Dictionary = {}
## Position in the battle's rule list (set by BattleTriggers.add); orders rules within one owner.
var sequence := 0


func _init(p_id: StringName, p_kind: StringName, p_owner_id: int = NO_OWNER,
		p_params: Dictionary = {}) -> void:
	id = p_id
	kind = p_kind
	owner_id = p_owner_id
	params = p_params.duplicate(true)


static func from_dict(d: Dictionary) -> TriggerRuleSpec:
	var spec := TriggerRuleSpec.new(StringName(str(d["id"])), StringName(str(d["kind"])), int(d["owner"]),
		d.get("params", {}))
	spec.sequence = int(d.get("seq", 0))
	return spec


func to_dict() -> Dictionary:
	return {"id": String(id), "kind": String(kind), "owner": owner_id, "params": params.duplicate(true),
		"seq": sequence}
