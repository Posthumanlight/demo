class_name StatModifierDef
extends Resource
## Data form of a stat modifier, used by effects, abilities, auras and heroes.
## Turned into a runtime StatModifier by StatChangeService.new_modifier.

@export var stat: StringName
@export var kind: StatModifier.Kind = StatModifier.Kind.ADD
@export var value: int = 0


static func create(p_stat: StringName, p_kind: StatModifier.Kind, p_value: int) -> StatModifierDef:
	var d := StatModifierDef.new()
	d.stat = p_stat
	d.kind = p_kind
	d.value = p_value
	return d


func validate(registry: StatRegistry) -> PackedStringArray:
	if not registry.has(stat):
		return PackedStringArray(["modifier targets unknown stat '%s'" % stat])
	if not registry.def_of(stat).modifiable:
		return PackedStringArray(["modifier targets non-modifiable stat '%s'" % stat])
	return PackedStringArray()


func to_runtime(registry: StatRegistry, source: StringName, order: int,
		condition: StatCondition = null) -> StatModifier:
	return StatModifier.new(registry.index_of(stat), kind, value, source, order, condition)
