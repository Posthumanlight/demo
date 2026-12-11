class_name TriggerFixtures
extends RefCounted
## Test helper: installs a prebuilt trigger rule (a TriggerListener or DamageHook object) into a battle,
## through the real path: a kind registered on the services (named after the rule's id) plus a rule spec
## in the battle's state. Rules are stateless, so the kind hands out the same object every time.


## Returns the installed spec. The rule's id and owner_id become the spec's.
static func install(services: BattleServices, state: BattleState, rule: TriggerRule) -> TriggerRuleSpec:
	services.trigger_kinds.register(rule.id, Fixed.new(rule))
	var result := services.trigger_kinds.install(state, TriggerRuleSpec.new(rule.id, rule.id, rule.owner_id))
	assert(result.is_ok())
	return result.value


class Fixed:
	extends TriggerRuleKind

	var _rule: TriggerRule

	func _init(rule: TriggerRule) -> void:
		_rule = rule

	func build(_spec: TriggerRuleSpec) -> Array[TriggerRule]:
		return [_rule]
