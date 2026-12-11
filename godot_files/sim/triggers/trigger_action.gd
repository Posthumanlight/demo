class_name TriggerAction
extends RefCounted
## What an after-phase trigger does (docs/design/conditions-and-events.md §4.2). It changes state only through
## the battle services (e.g. DamageService.deal for damage) and returns the events it caused; the dispatcher
## queues them (cause = the listener's id, depth + 1), so they can trigger further rules.
## Code-registered for now; data-defined operations (abilities.md §6) will be TriggerAction subclasses too.


func run(_state: BattleState, _context: ConditionContext, _services: TriggerServices) -> Array[BattleEvent]:
	push_error("%s must override run()" % get_script().resource_path)
	assert(false)
	return []
