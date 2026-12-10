class_name StatDef
extends Resource
## One stat in the open stat system (docs/design/units-and-stats.md §2.1). Lives in the StatCatalog.

const UNBOUNDED := 1_000_000

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var default_value: int = 0
## If set, a unit that doesn't define this stat uses that stat's base value instead of default_value.
@export var default_from: StringName = &""
@export var min_value: int = 0
@export var max_value: int = UNBOUNDED
## False for stats that must never change in battle (e.g. size).
@export var modifiable: bool = true
## True if the value describes one creature of a stack (hp, attack).
@export var per_creature: bool = false


static func create(p_id: StringName, p_default: int = 0, p_min: int = 0, p_max: int = UNBOUNDED,
		p_modifiable: bool = true, p_default_from: StringName = &"") -> StatDef:
	var d := StatDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.default_value = p_default
	d.min_value = p_min
	d.max_value = p_max
	d.modifiable = p_modifiable
	d.default_from = p_default_from
	return d


func clamp_value(value: int) -> int:
	return clampi(value, min_value, max_value)


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("stat has an empty id")
	if min_value > max_value:
		errors.append("stat '%s': min %d > max %d" % [id, min_value, max_value])
	elif default_value < min_value or default_value > max_value:
		errors.append("stat '%s': default %d outside %d..%d" % [id, default_value, min_value, max_value])
	return errors
