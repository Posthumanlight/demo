class_name ActorTypeCompiler
extends RefCounted
## Resolves an ActorDef's parent chain into an ActorType and validates it against a stat registry and the
## tag registry (docs/design/units-and-stats.md §4.1–4.2, tags.md, abilities.md). Inheritance rules for every
## kind of actor (units, commanders) live only here; a kind adds its own fields through `extra`.


## Fills `into` from `def` and its parents. `kind` names the actor in errors ("unit 'x': unknown stat 'y'").
## `extra` (optional) is called as `extra.call(chain: Array[ActorDef], type: ActorType) -> PackedStringArray`
## once the shared fields are filled and valid (root-first chain); it sets the kind's own fields and returns
## its errors.
static func compile(def: ActorDef, stats: StatRegistry, tags: TagRegistry, into: ActorType, kind: String,
		extra: Callable = Callable()) -> SimResult:
	if def == null:
		return SimResult.fail(PackedStringArray(["no %s definition" % kind]))
	var chain_result := _chain(def, kind)
	if not chain_result.is_ok():
		return chain_result
	var chain: Array[ActorDef] = chain_result.value

	var stat_values: Dictionary[StringName, int] = {}
	var tag_list: Array = []
	var abilities: Array = []
	var display_name := ""
	var errors := PackedStringArray()
	var label := "%s '%s'" % [kind, def.id]
	for d in chain:
		for stat_id: StringName in d.stats:
			stat_values[stat_id] = d.stats[stat_id]
		_merge(tag_list, d.tags, d.tags_removed, func(tag: StringName) -> StringName: return tag)
		for ability in d.abilities:
			if ability == null:
				errors.append("%s: null ability" % label)
		_merge(abilities, d.abilities.filter(func(a: AbilityDef) -> bool: return a != null), d.abilities_removed,
			func(a: AbilityDef) -> StringName: return a.id)
		if d.display_name != "":
			display_name = d.display_name

	if def.id == &"":
		errors.append("%s has an empty id" % kind)
	for stat_id in stat_values:
		if not stats.has(stat_id):
			errors.append("%s: unknown stat '%s'" % [label, stat_id])
			continue
		var stat_def := stats.def_of(stat_id)
		var value: int = stat_values[stat_id]
		if value < stat_def.min_value or value > stat_def.max_value:
			errors.append("%s: %s = %d outside %d..%d" % [label, stat_id, value, stat_def.min_value, stat_def.max_value])
	var typed_tags: Array[StringName] = []
	typed_tags.assign(tag_list)
	for d in chain:
		for tag in tags.unknown(d.tags + d.tags_removed):
			errors.append("%s: unknown tag '%s'" % [label, tag])
	var typed_abilities: Array[AbilityDef] = []
	typed_abilities.assign(abilities)
	for ability in typed_abilities:
		for e in ability.validate(stats, tags):
			errors.append("%s: %s" % [label, e])
	if not errors.is_empty():
		return SimResult.fail(errors)

	into.id = def.id
	into.display_name = display_name if display_name != "" else String(def.id).capitalize()
	into.definition = def
	into.base_stats = stats.build_base(stat_values)
	# StringName's < compares internal pointers, which differ between runs: sort by text for determinism.
	typed_tags.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	into.tags = typed_tags
	into.effective_tags = tags.expand(typed_tags)
	into.abilities = typed_abilities
	if extra.is_valid():
		var extra_errors: PackedStringArray = extra.call(chain, into)
		if not extra_errors.is_empty():
			return SimResult.fail(extra_errors)
	return SimResult.ok(into)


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


## Root-first list of definitions, or an error on a cycle or on a parent of another kind than `def`.
static func _chain(def: ActorDef, kind: String) -> SimResult:
	var chain: Array[ActorDef] = []
	var current := def
	while current != null:
		if chain.has(current):
			return SimResult.fail(PackedStringArray(["%s '%s': parent chain forms a cycle" % [kind, def.id]]))
		if current.get_script() != def.get_script():
			return SimResult.fail(PackedStringArray(
				["%s '%s': parent '%s' is not a %s" % [kind, def.id, current.id, kind]]))
		chain.append(current)
		current = current.parent
	chain.reverse()
	return SimResult.ok(chain)
