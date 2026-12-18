class_name UnitVisualCatalog
extends RefCounted
## Every shipped unit visual, by unit id. Created once in a composition root (load_default) and passed in.

const VISUALS_ROOT := "res://client/units/visuals/"

var _by_id: Dictionary[StringName, UnitVisualDef] = {}


## Fails when two visuals name the same unit.
static func from_defs(defs: Array) -> SimResult:
	var indexed := IdCatalog.build(defs, &"unit_id", "visuals")
	if not indexed.is_ok():
		return indexed
	var catalog := new()
	catalog._by_id.assign(indexed.value)
	return SimResult.ok(catalog)


## The shipped visuals. Invalid shipped data is a programming error (covered by tests).
static func load_default() -> UnitVisualCatalog:
	var defs: Array = []
	for path in ContentIndex.files(VISUALS_ROOT):
		defs.append(load(path))
	var result := from_defs(defs)
	if not result.is_ok():
		push_error("invalid shipped unit visuals: %s" % [result.errors])
		return null
	return result.value


## The visual of `def`, else of its nearest ancestor (upgrades look like their base until they get their own).
func visual_for(def: ActorDef) -> UnitVisualDef:
	var current := def
	while current != null:
		if _by_id.has(current.id):
			return _by_id[current.id]
		current = current.parent
	return null


func ids() -> Array[StringName]:
	var result: Array[StringName] = _by_id.keys()
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return result
