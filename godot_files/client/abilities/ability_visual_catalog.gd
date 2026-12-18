class_name AbilityVisualCatalog
extends RefCounted
## Every shipped ability visual, by ability id. Created once in a composition root (load_default) and passed in.

const ROOT := "res://client/abilities/visuals/"

var _by_id: Dictionary[StringName, AbilityVisualDef] = {}


## Fails when two visuals name the same ability.
static func from_defs(defs: Array) -> SimResult:
	var indexed := IdCatalog.build(defs, &"ability_id", "ability visuals")
	if not indexed.is_ok():
		return indexed
	var catalog := new()
	catalog._by_id.assign(indexed.value)
	return SimResult.ok(catalog)


## The shipped visuals. Invalid shipped data is a programming error (covered by tests).
static func load_default() -> AbilityVisualCatalog:
	var defs: Array = []
	for path in ContentIndex.files(ROOT):
		defs.append(load(path))
	var result := from_defs(defs)
	if not result.is_ok():
		push_error("invalid shipped ability visuals: %s" % [result.errors])
		return null
	return result.value


## The ability's own visual, or null.
func visual_for(ability_id: StringName) -> AbilityVisualDef:
	return _by_id.get(ability_id)


func ids() -> Array[StringName]:
	var result: Array[StringName] = _by_id.keys()
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return result
