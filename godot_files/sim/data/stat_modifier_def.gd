class_name StatModifierDef
extends Resource
## Data form of a stat modifier, used by effects, abilities, auras and commanders.
## Turned into a runtime StatModifier by StatChangeService.new_modifier (or PassiveAbilities at unit
## construction). An optional condition makes it count only in matching interactions
## ("+100 % attack vs [Infantry]").

@export var stat: StringName
@export var kind: StatModifier.Kind = StatModifier.Kind.ADD
@export var value: int = 0
## Null = always active.
@export var condition: Condition


static func create(p_stat: StringName, p_kind: StatModifier.Kind, p_value: int,
		p_condition: Condition = null) -> StatModifierDef:
	var d := StatModifierDef.new()
	d.stat = p_stat
	d.kind = p_kind
	d.value = p_value
	d.condition = p_condition
	return d


## Checks the stat against `registry`; with `tags` also checks the condition's data.
func validate(registry: StatRegistry, tags: TagRegistry = null) -> PackedStringArray:
	if not registry.has(stat):
		return PackedStringArray(["modifier targets unknown stat '%s'" % stat])
	if not registry.def_of(stat).modifiable:
		return PackedStringArray(["modifier targets non-modifiable stat '%s'" % stat])
	if condition != null and tags != null:
		return condition.validate(tags, registry)
	return PackedStringArray()


## `condition_override` replaces the data's condition when given.
func to_runtime(registry: StatRegistry, source: StringName, order: int,
		condition_override: Condition = null) -> StatModifier:
	var used := condition_override if condition_override != null else condition
	return StatModifier.new(registry.index_of(stat), kind, value, source, order, used)
