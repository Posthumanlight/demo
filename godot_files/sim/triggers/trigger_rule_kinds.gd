class_name TriggerRuleKinds
extends RefCounted
## The registry of trigger rule kinds (BattleServices.trigger_kinds; conditions-and-events.md §4.6).
## Turns a battle's TriggerRuleSpecs into rules. New kinds are registered, never special-cased.

var _kinds: Dictionary[StringName, TriggerRuleKind] = {}


func register(kind_id: StringName, kind: TriggerRuleKind) -> TriggerRuleKinds:
	_kinds[kind_id] = kind
	return self


func has(kind_id: StringName) -> bool:
	return _kinds.has(kind_id)


## Errors for this spec: an empty id, an unknown kind, or the kind's own parameter errors.
func validate(spec: TriggerRuleSpec) -> PackedStringArray:
	if spec.id == &"":
		return PackedStringArray(["trigger rule has no id"])
	if not has(spec.kind):
		return PackedStringArray(["trigger rule '%s' has unknown kind '%s'" % [spec.id, spec.kind]])
	var errors := PackedStringArray()
	for e in _kinds[spec.kind].validate(spec.params):
		errors.append("trigger rule '%s': %s" % [spec.id, e])
	return errors


## Errors for every rule of a battle (e.g. after loading a snapshot).
func validate_all(triggers: BattleTriggers) -> PackedStringArray:
	var errors := PackedStringArray()
	for spec in triggers.specs():
		errors.append_array(validate(spec))
	return errors


## The one way code adds a rule to a battle: validates it, then adds it to state.triggers.
## SimResult with the spec.
func install(state: BattleState, spec: TriggerRuleSpec) -> SimResult:
	var errors := validate(spec)
	if not errors.is_empty():
		return SimResult.fail(errors)
	state.triggers.add(spec)
	return SimResult.ok(spec)


## The rules of `spec`, with id, owner and sequence taken from the spec. [] for an unknown kind
## (validated rule lists never contain one).
func build(spec: TriggerRuleSpec) -> Array[TriggerRule]:
	var kind: TriggerRuleKind = _kinds.get(spec.kind)
	if kind == null:
		return []
	var rules := kind.build(spec)
	for rule in rules:
		rule.id = spec.id
		rule.owner_id = spec.owner_id
		rule.sequence = spec.sequence
	return rules
