class_name AbilityDef
extends Resource
## An ability as data (docs/design/abilities.md). One .tres per ability in data/abilities/.
## Implemented so far:
## - PASSIVE (§7.1): stat modifiers (each optionally conditional) and granted tags, installed on the unit when
##   it is created;
## - ACTIVE (§3): built from data blocks: targeting (§5), costs (§4), the turn flags and operations (§6).
## The other kinds are reserved for later milestones.

enum Kind { PASSIVE, ACTIVE, TRIGGER, AURA, REACTION }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var kind: Kind = Kind.PASSIVE
## What the ability is ([Fire], [Ranged]...), for immunities, restrictions and bonuses.
@export var tags: Array[StringName] = []
## Passive: modifiers on the owner (source "ability:<id>").
@export var modifiers: Array[StatModifierDef] = []
## Passive: tags the owner has while it has this ability.
@export var granted_tags: Array[StringName] = []
## Active: what it can be aimed at.
@export var targeting: AbilityTargeting
## Active: all must be payable to use it; all are paid together.
@export var costs: Array[AbilityCost] = []
## Active: uses one of the owner's actions_per_turn. False = a free ability.
@export var consumes_action: bool = true
## Active: the owner's turn ends after it resolves.
@export var ends_turn: bool = false
## Active: what it does, in order, for each affected target.
@export var operations: Array[AbilityOperation] = []


static func create(p_id: StringName, p_modifiers: Array[StatModifierDef] = [],
		p_granted_tags: Array[StringName] = []) -> AbilityDef:
	var d := AbilityDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.modifiers = p_modifiers.duplicate()
	d.granted_tags = p_granted_tags.duplicate()
	return d


## The modifier/tag source id of this ability on a unit.
func source_id() -> StringName:
	return StringName("ability:%s" % id)


## Tag carrier (the `ability` role of conditions and damage): the ability's own tags.
func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func is_active() -> bool:
	return kind == Kind.ACTIVE


## Checks the ability against the holder's catalog registry `stats` (unit or commander catalog): term stats
## and OWN pools must exist there. SIDE pools are checked separately (validate_side_pools).
func validate(stats: StatRegistry, tag_registry: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "ability '%s'" % id
	if id == &"":
		errors.append("ability has an empty id")
	if kind != Kind.PASSIVE and kind != Kind.ACTIVE:
		errors.append("%s: only passive and active abilities are supported so far" % label)
	if kind == Kind.ACTIVE:
		for e in _validate_active(stats, tag_registry):
			errors.append("%s: %s" % [label, e])
	for tag in tag_registry.unknown(tags + granted_tags):
		errors.append("%s: unknown tag '%s'" % [label, tag])
	for mod in modifiers:
		if mod == null:
			errors.append("%s: null modifier" % label)
			continue
		for e in mod.validate(stats, tag_registry):
			errors.append("%s: %s" % [label, e])
	return errors


## Errors in the SIDE pool costs, checked against the commander catalog registry (side pools such as Tactics
## Points live there). Separate from validate because the holder compilers only have the holder's catalog;
## the data-integrity tests call it for every shipped ability.
func validate_side_pools(side_stats: StatRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	for cost in costs:
		if cost == null:
			continue
		for e in cost.validate_side_pools(side_stats):
			errors.append("ability '%s': %s" % [id, e])
	return errors


func _validate_active(stats: StatRegistry, tag_registry: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if targeting == null:
		errors.append("active ability needs targeting")
	else:
		errors.append_array(targeting.validate(stats, tag_registry))
	# Two costs on one resource (e.g. one pool) would each pass its check but be paid one after the other, so
	# the second could fail after the first was paid (a half-paid ability): one cost per resource.
	var resources_seen: Dictionary[String, bool] = {}
	for cost in costs:
		if cost == null:
			errors.append("null cost")
			continue
		errors.append_array(cost.validate(stats, tag_registry))
		var resource := cost.resource_key()
		if resource == "":
			continue
		if resources_seen.has(resource):
			errors.append("two costs on %s; merge them into one" % resource)
		resources_seen[resource] = true
	if operations.is_empty():
		errors.append("active ability needs at least one operation")
	for op in operations:
		if op == null:
			errors.append("null operation")
		else:
			errors.append_array(op.validate(stats, tag_registry))
	return errors
