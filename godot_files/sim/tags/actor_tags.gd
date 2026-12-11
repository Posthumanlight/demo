class_name ActorTags
extends RefCounted
## An actor's effective tags (docs/design/tags.md §2, §3.1): its type's tags expanded through `grants`, plus
## tags granted at runtime by sources (passive abilities now, effects later), also expanded.
## Rules ask has(); they never look at the type's declared tags.

var _registry: TagRegistry
var _base: Array[StringName] = []
## Source (e.g. &"ability:anti_infantry") -> the expanded tags it grants.
var _granted: Dictionary[StringName, Array] = {}
var _effective: Dictionary[StringName, bool] = {}


func _init(registry: TagRegistry, base_effective: Array[StringName]) -> void:
	_registry = registry
	_base = base_effective.duplicate()
	_rebuild()


func has(tag: StringName) -> bool:
	return _effective.has(tag)


## Grants `tags` (expanded through `grants`) while `source` holds them. Re-granting replaces.
func grant(source: StringName, tags: Array[StringName]) -> void:
	_granted[source] = _registry.expand(tags)
	_rebuild()


func revoke(source: StringName) -> void:
	if _granted.erase(source):
		_rebuild()


## The effective set, sorted by text. `visible_only` drops tags the catalog marks as hidden (for UI).
func effective(visible_only: bool = false) -> Array[StringName]:
	var out: Array[StringName] = []
	for tag: StringName in _effective:
		var def := _registry.def_of(tag)
		if not visible_only or def == null or def.visible:
			out.append(tag)
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## Display name of a tag ("[Infantry]" style names come from the catalog).
func display_name(tag: StringName) -> String:
	var def := _registry.def_of(tag)
	return def.display_name if def != null and def.display_name != "" else String(tag)


func _rebuild() -> void:
	_effective.clear()
	for tag in _base:
		_effective[tag] = true
	for source: StringName in _granted:
		for tag: StringName in _granted[source]:
			_effective[tag] = true
