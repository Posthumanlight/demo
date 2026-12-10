class_name StatContext
extends RefCounted
## The interaction a conditional stat is read for (docs/design/conditions-and-events.md §1 roles).
## Roles are plain references so the stat system stays independent of battle classes.

var self_holder: RefCounted
var source: RefCounted
var target: RefCounted
var ability: RefCounted


func _init(p_self: RefCounted = null, p_source: RefCounted = null, p_target: RefCounted = null,
		p_ability: RefCounted = null) -> void:
	self_holder = p_self
	source = p_source
	target = p_target
	ability = p_ability
