class_name TagCatalog
extends Resource
## Every tag of the game (data/tags/tag_catalog.tres; docs/design/tags.md). Units and abilities may only use
## tags defined here.

@export var tags: Array[TagDef] = []


static func create(p_tags: Array[TagDef]) -> TagCatalog:
	var c := TagCatalog.new()
	c.tags = p_tags.duplicate()
	return c


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var by_id: Dictionary[StringName, TagDef] = {}
	for def in tags:
		if def == null or def.id == &"":
			errors.append("catalog has a tag without id")
			continue
		if by_id.has(def.id):
			errors.append("duplicate tag id '%s'" % def.id)
		by_id[def.id] = def
	for def: TagDef in by_id.values():
		for granted in def.grants:
			if not by_id.has(granted):
				errors.append("tag '%s' grants unknown tag '%s'" % [def.id, granted])
	if errors.is_empty():
		for def: TagDef in by_id.values():
			if _reaches(def.id, def.id, by_id, {}):
				errors.append("tag '%s': grants form a cycle" % def.id)
	for id in CombatTags.REQUIRED:
		if not by_id.has(id):
			errors.append("required tag '%s' is missing" % id)
	return errors


## True if `goal` is reachable from `from` through one or more grants.
static func _reaches(from: StringName, goal: StringName, by_id: Dictionary[StringName, TagDef],
		seen: Dictionary) -> bool:
	for granted in by_id[from].grants:
		if granted == goal:
			return true
		if seen.has(granted):
			continue
		seen[granted] = true
		if _reaches(granted, goal, by_id, seen):
			return true
	return false
