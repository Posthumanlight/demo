class_name AbilityDef
extends Resource
## An ability as data (docs/design/abilities.md). One .tres per ability in data/abilities/.
## Implemented so far: PASSIVE abilities (§7.1): stat modifiers (each optionally conditional) and granted
## tags, installed on the unit when it is created. The other kinds are reserved for later milestones.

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


func validate(stats: StatRegistry, tag_registry: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "ability '%s'" % id
	if id == &"":
		errors.append("ability has an empty id")
	if kind != Kind.PASSIVE:
		errors.append("%s: only passive abilities are supported so far" % label)
	for tag in tag_registry.unknown(tags + granted_tags):
		errors.append("%s: unknown tag '%s'" % [label, tag])
	for mod in modifiers:
		if mod == null:
			errors.append("%s: null modifier" % label)
			continue
		for e in mod.validate(stats, tag_registry):
			errors.append("%s: %s" % [label, e])
	return errors
