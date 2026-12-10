class_name StatCondition
extends RefCounted
## Gate for conditional modifiers ("+25 % attack vs [Cavalry]"). Concrete conditions come with the
## conditions system (docs/design/conditions-and-events.md §2). Subclasses must override is_met.


func is_met(_context: StatContext) -> bool:
	push_error("%s must override is_met()" % get_script().resource_path)
	assert(false)
	return false
