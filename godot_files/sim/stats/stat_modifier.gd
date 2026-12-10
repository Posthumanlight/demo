class_name StatModifier
extends RefCounted
## A runtime change to one stat (docs/design/units-and-stats.md §3).
## Created through StatChangeService.new_modifier (from a StatModifierDef) or directly in tests.

enum Kind { ADD, PERCENT, MULTIPLY, SET }

var stat_index: int
var kind: Kind
## ADD: flat. PERCENT: +20 = +20 %. MULTIPLY: 50 = x0.5. SET: the new value.
var value: int
## Who owns this modifier (an effect instance, an aura, "acid"); used to remove it.
var source: StringName
## Battle-wide application counter: fixes the order of MULTIPLY and SET modifiers.
var order: int
## Null = always active. Otherwise only counted when evaluating within a matching interaction.
var condition: StatCondition


func _init(p_stat_index: int, p_kind: Kind, p_value: int, p_source: StringName = &"", p_order: int = 0,
		p_condition: StatCondition = null) -> void:
	stat_index = p_stat_index
	kind = p_kind
	value = p_value
	source = p_source
	order = p_order
	condition = p_condition


func is_conditional() -> bool:
	return condition != null


## True if the modifier counts in this context (unconditional ones always do).
func applies(context: StatContext) -> bool:
	return condition == null or (context != null and condition.is_met(context))
