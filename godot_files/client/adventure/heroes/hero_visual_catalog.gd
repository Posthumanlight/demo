class_name HeroVisualCatalog
extends RefCounted
## Every shipped hero visual, by hero id. Created once in a composition root (load_default) and passed in.

const VISUALS_ROOT := "res://client/adventure/heroes/visuals/"

var _by_id: Dictionary[StringName, HeroVisualDef] = {}


## Fails when two visuals name the same hero.
static func from_defs(defs: Array) -> SimResult:
	var indexed := IdCatalog.build(defs, &"hero_id", "hero visuals")
	if not indexed.is_ok():
		return indexed
	var catalog := new()
	catalog._by_id.assign(indexed.value)
	return SimResult.ok(catalog)


## The shipped visuals. Invalid shipped data is a programming error (covered by tests).
static func load_default() -> HeroVisualCatalog:
	var defs: Array = []
	for path in ContentIndex.files(VISUALS_ROOT):
		defs.append(load(path))
	var result := from_defs(defs)
	if not result.is_ok():
		push_error("invalid shipped hero visuals: %s" % [result.errors])
		return null
	return result.value


## Null for a hero without one.
func visual_for(hero_id: StringName) -> HeroVisualDef:
	return _by_id.get(hero_id)


## Sorted.
func ids() -> Array[StringName]:
	var result: Array[StringName] = _by_id.keys()
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return result
