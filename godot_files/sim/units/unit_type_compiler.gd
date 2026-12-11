class_name UnitTypeCompiler
extends RefCounted
## Resolves a UnitDef's parent chain into a UnitType and validates it against the stat and tag registries
## (docs/design/units-and-stats.md §4.1–4.2, tags.md, abilities.md). Inheritance rules live only here.


static func compile(def: UnitDef, stats: StatRegistry, tag_registry: TagRegistry) -> SimResult:
	if def == null:
		return SimResult.fail(PackedStringArray(["no unit definition"]))
	var chain_result := _chain(def)
	if not chain_result.is_ok():
		return chain_result
	var chain: Array[UnitDef] = chain_result.value

	var stat_values: Dictionary[StringName, int] = {}
	var tags: Array = []
	var abilities: Array = []
	var display_name := ""
	var mode := &""
	var errors := PackedStringArray()
	var label := "unit '%s'" % def.id
	for d in chain:
		for stat_id: StringName in d.stats:
			stat_values[stat_id] = d.stats[stat_id]
		_merge(tags, d.tags, d.tags_removed, func(tag: StringName) -> StringName: return tag)
		for ability in d.abilities:
			if ability == null:
				errors.append("%s: null ability" % label)
		_merge(abilities, d.abilities.filter(func(a: AbilityDef) -> bool: return a != null), d.abilities_removed,
			func(a: AbilityDef) -> StringName: return a.id)
		if d.display_name != "":
			display_name = d.display_name
		if d.movement_mode != &"":
			mode = d.movement_mode

	if def.id == &"":
		errors.append("unit has an empty id")
	for stat_id in stat_values:
		if not stats.has(stat_id):
			errors.append("%s: unknown stat '%s'" % [label, stat_id])
			continue
		var stat_def := stats.def_of(stat_id)
		var value: int = stat_values[stat_id]
		if value < stat_def.min_value or value > stat_def.max_value:
			errors.append("%s: %s = %d outside %d..%d" % [label, stat_id, value, stat_def.min_value, stat_def.max_value])
	var typed_tags: Array[StringName] = []
	typed_tags.assign(tags)
	for d in chain:
		for tag in tag_registry.unknown(d.tags + d.tags_removed):
			errors.append("%s: unknown tag '%s'" % [label, tag])
	var typed_abilities: Array[AbilityDef] = []
	typed_abilities.assign(abilities)
	for ability in typed_abilities:
		for e in ability.validate(stats, tag_registry):
			errors.append("%s: %s" % [label, e])
	if not errors.is_empty():
		return SimResult.fail(errors)

	var t := UnitType.new()
	t.id = def.id
	t.display_name = display_name if display_name != "" else String(def.id).capitalize()
	t.definition = def
	t.base_stats = stats.build_base(stat_values)
	# StringName's < compares internal pointers, which differ between runs: sort by text for determinism.
	typed_tags.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	t.tags = typed_tags
	t.effective_tags = tag_registry.expand(typed_tags)
	t.abilities = typed_abilities
	t.movement_mode = mode if mode != &"" else UnitDef.MODE_GROUND
	t.size = t.base_stats[stats.index_of(StatIds.SIZE)]
	return SimResult.ok(t)


## Inheritance of a list along the chain: adds the variant's items (no duplicates by key), then removes the
## items whose key the variant lists as removed. Shared by tags and abilities.
static func _merge(list: Array, added: Array, removed: Array[StringName], key: Callable) -> void:
	for item in added:
		var k: StringName = key.call(item)
		if not list.any(func(existing: Variant) -> bool: return key.call(existing) == k):
			list.append(item)
	for k in removed:
		for i in range(list.size() - 1, -1, -1):
			if key.call(list[i]) == k:
				list.remove_at(i)


## Root-first list of definitions, or an error on a cycle.
static func _chain(def: UnitDef) -> SimResult:
	var chain: Array[UnitDef] = []
	var current := def
	while current != null:
		if chain.has(current):
			return SimResult.fail(PackedStringArray(["unit '%s': parent chain forms a cycle" % def.id]))
		chain.append(current)
		current = current.parent
	chain.reverse()
	return SimResult.ok(chain)
