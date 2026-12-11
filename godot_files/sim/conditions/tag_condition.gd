class_name TagCondition
extends Condition
## `tags(role, query)` (docs/design/conditions-and-events.md §2): true when the role's effective tags match
## the query. False when the role is absent from the context.

@export var role: StringName = ConditionContext.TARGET
@export var query: TagQuery


static func create(p_role: StringName, p_query: TagQuery) -> TagCondition:
	var c := TagCondition.new()
	c.role = p_role
	c.query = p_query
	return c


func is_met(context: ConditionContext) -> bool:
	if context == null or query == null:
		return false
	var carrier := context.role(role)
	return carrier != null and query.matches(carrier)


func validate(tags: TagRegistry, _stats: StatRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if not role in [ConditionContext.SELF, ConditionContext.SOURCE, ConditionContext.TARGET,
			ConditionContext.ABILITY, ConditionContext.EVENT]:
		errors.append("tag condition has unknown role '%s'" % role)
	if query == null:
		errors.append("tag condition has no query")
	else:
		errors.append_array(query.validate(tags))
	return errors
