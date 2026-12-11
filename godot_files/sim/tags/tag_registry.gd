class_name TagRegistry
extends RefCounted
## Runtime view of a validated TagCatalog: lookups and the `grants` closure (docs/design/tags.md §2).
## Immutable once built; shared by the whole game.

var _defs: Dictionary[StringName, TagDef] = {}
## Memoized closure per tag (the tag itself plus everything it grants, transitively).
var _closure: Dictionary[StringName, Array] = {}


## Validates the catalog and returns SimResult with a TagRegistry.
static func create(catalog: TagCatalog) -> SimResult:
	if catalog == null:
		return SimResult.fail(PackedStringArray(["no tag catalog"]))
	var errors := catalog.validate()
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(TagRegistry.new(catalog))


## Use create(); this assumes a valid catalog.
func _init(catalog: TagCatalog) -> void:
	for def in catalog.tags:
		_defs[def.id] = def


func has(id: StringName) -> bool:
	return _defs.has(id)


func def_of(id: StringName) -> TagDef:
	return _defs.get(id)


## The effective set of `tags`: each tag plus everything it grants, transitively. Sorted by text
## (deterministic). Unknown tags are kept as they are (validation reports them elsewhere).
func expand(tags: Array[StringName]) -> Array[StringName]:
	var seen: Dictionary[StringName, bool] = {}
	for tag in tags:
		for t: StringName in _closure_of(tag):
			seen[t] = true
	var out: Array[StringName] = []
	out.assign(seen.keys())
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## Tags of `tags` that the catalog doesn't define.
func unknown(tags: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for tag in tags:
		if not _defs.has(tag):
			out.append(tag)
	return out


func _closure_of(tag: StringName) -> Array:
	if _closure.has(tag):
		return _closure[tag]
	var out: Array = [tag]
	if _defs.has(tag):
		for granted in _defs[tag].grants:
			for t in _closure_of(granted):
				if not out.has(t):
					out.append(t)
	_closure[tag] = out
	return out
