class_name Condition
extends Resource
## A yes/no test on an interaction (docs/design/conditions-and-events.md §2). Conditions are data and
## evaluator at once: stateless Resources, authored in .tres files and evaluated directly. They never
## change battle state. Subclasses override is_met (and validate when they reference data ids).


func is_met(_context: ConditionContext) -> bool:
	push_error("%s must override is_met()" % get_script().resource_path)
	assert(false)
	return false


## Errors in the condition's data (unknown tags, unknown stats), checked when units and abilities compile.
## Takes the registries rather than RulesData so condition scripts don't depend on the rules/compiler
## scripts (keeps script references acyclic).
func validate(_tags: TagRegistry, _stats: StatRegistry) -> PackedStringArray:
	return PackedStringArray()
