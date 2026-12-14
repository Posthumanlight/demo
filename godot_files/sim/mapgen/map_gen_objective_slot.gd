class_name MapGenObjectiveSlot
extends Resource
## Where the generator puts objective sites (procedural-battle-maps.md §3).

enum Rule { CENTRE, FLANK, PER_LANE }

@export var rule: Rule = Rule.CENTRE
@export var role: StringName = &"objective"


static func create(p_rule: Rule, p_role: StringName = &"objective") -> MapGenObjectiveSlot:
	var s := MapGenObjectiveSlot.new()
	s.rule = p_rule
	s.role = p_role
	return s


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if role == &"":
		errors.append("objective slot has an empty role")
	if rule < Rule.CENTRE or rule > Rule.PER_LANE:
		errors.append("objective slot rule %d is unknown" % rule)
	return errors
