class_name UnitTypeCompiler
extends RefCounted
## Resolves a UnitDef's parent chain into a UnitType and validates it against the stat registry
## (docs/design/units-and-stats.md §4.1–4.2). Inheritance rules live only here.


static func compile(def: UnitDef, registry: StatRegistry) -> SimResult:
	if def == null:
		return SimResult.fail(PackedStringArray(["no unit definition"]))
	var chain_result := _chain(def)
	if not chain_result.is_ok():
		return chain_result
	var chain: Array[UnitDef] = chain_result.value

	var stats: Dictionary[StringName, int] = {}
	var tags: Array[StringName] = []
	var display_name := ""
	var mode := &""
	for d in chain:
		for stat_id: StringName in d.stats:
			stats[stat_id] = d.stats[stat_id]
		for tag in d.tags:
			if not tags.has(tag):
				tags.append(tag)
		for tag in d.tags_removed:
			tags.erase(tag)
		if d.display_name != "":
			display_name = d.display_name
		if d.movement_mode != &"":
			mode = d.movement_mode

	var label := "unit '%s'" % def.id
	var errors := PackedStringArray()
	if def.id == &"":
		errors.append("unit has an empty id")
	for stat_id in stats:
		if not registry.has(stat_id):
			errors.append("%s: unknown stat '%s'" % [label, stat_id])
			continue
		var stat_def := registry.def_of(stat_id)
		var value: int = stats[stat_id]
		if value < stat_def.min_value or value > stat_def.max_value:
			errors.append("%s: %s = %d outside %d..%d" % [label, stat_id, value, stat_def.min_value, stat_def.max_value])
	if not errors.is_empty():
		return SimResult.fail(errors)

	var t := UnitType.new()
	t.id = def.id
	t.display_name = display_name if display_name != "" else String(def.id).capitalize()
	t.definition = def
	t.base_stats = registry.build_base(stats)
	# StringName's < compares internal pointers, which differ between runs: sort by text for determinism.
	tags.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	t.tags = tags
	t.movement_mode = mode if mode != &"" else UnitDef.MODE_GROUND
	t.size = t.base_stats[registry.index_of(StatIds.SIZE)]
	return SimResult.ok(t)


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
