class_name ConditionContext
extends RefCounted
## The situation a condition is asked about (docs/design/conditions-and-events.md §1): named roles plus the
## battle. Shared by stat modifiers, triggers and (later) abilities, effects and auras.
## Roles are plain object references (tag carriers, units, events), so this class depends on no battle
## class (that also keeps script references acyclic).

const SELF := &"self"
const SOURCE := &"source"
const TARGET := &"target"
const ABILITY := &"ability"
const EVENT := &"event"

## The BattleState the condition is evaluated in (may be null for pure stat tests).
var state: RefCounted
## The owner of the rule being evaluated (the modifier's holder, the trigger's owner).
var self_holder: Object
var source: Object
var target: Object
## The ability (or a TagSet of its tags) being used.
var ability: Object
## The event being reacted to (triggers).
var event: Object


func _init(p_self: Object = null, p_source: Object = null, p_target: Object = null, p_ability: Object = null,
		p_event: Object = null, p_state: RefCounted = null) -> void:
	self_holder = p_self
	source = p_source
	target = p_target
	ability = p_ability
	event = p_event
	state = p_state


## The object playing `role_name`, or null.
func role(role_name: StringName) -> Object:
	match role_name:
		SELF:
			return self_holder
		SOURCE:
			return source
		TARGET:
			return target
		ABILITY:
			return ability
		EVENT:
			return event
	return null


## The same interaction seen from another holder (source stats are read with the source as `self`).
## Static on purpose (CLAUDE.md leak traps: no own class_name inside instance methods).
static func viewed_by(context: ConditionContext, holder: Object) -> ConditionContext:
	return ConditionContext.new(holder, context.source, context.target, context.ability, context.event,
		context.state)
