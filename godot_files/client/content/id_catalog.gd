class_name IdCatalog
extends RefCounted
## Indexes client content defs (unit visuals, ability visuals) by an id property. The one "by id, fail on
## duplicates" routine for client catalogs.


## `key` names the id property of each def. Value: Dictionary[StringName, Resource]. Fails on a repeated id
## ("two <what> for '<id>'").
static func build(defs: Array, key: StringName, what: String) -> SimResult:
	var by_id: Dictionary[StringName, Resource] = {}
	var errors := PackedStringArray()
	for def: Resource in defs:
		var id := StringName(def.get(key))
		if by_id.has(id):
			errors.append("two %s for '%s'" % [what, id])
		else:
			by_id[id] = def
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(by_id)
