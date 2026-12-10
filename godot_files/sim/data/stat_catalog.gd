class_name StatCatalog
extends Resource
## All stat and pool definitions of the game (data/stats/stat_catalog.tres).
## The order of `stats` is the index order of every stat array at runtime.

@export var stats: Array[StatDef] = []
@export var pools: Array[PoolDef] = []


static func create(p_stats: Array[StatDef], p_pools: Array[PoolDef] = []) -> StatCatalog:
	var c := StatCatalog.new()
	c.stats = p_stats.duplicate()
	c.pools = p_pools.duplicate()
	return c


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var by_id: Dictionary[StringName, StatDef] = {}
	for def in stats:
		if def == null:
			errors.append("catalog has a null stat")
			continue
		errors.append_array(def.validate())
		if by_id.has(def.id):
			errors.append("duplicate stat id '%s'" % def.id)
		by_id[def.id] = def
	for id in StatIds.REQUIRED:
		if not by_id.has(id):
			errors.append("required stat '%s' is missing" % id)
	for def in by_id.values():
		errors.append_array(_validate_default_from(def, by_id))
	var pool_ids: Dictionary[StringName, bool] = {}
	for pool in pools:
		if pool == null or pool.id == &"":
			errors.append("catalog has a pool without id")
			continue
		if pool_ids.has(pool.id):
			errors.append("duplicate pool id '%s'" % pool.id)
		pool_ids[pool.id] = true
		if not by_id.has(pool.max_stat):
			errors.append("pool '%s': unknown max stat '%s'" % [pool.id, pool.max_stat])
		if pool.regen_stat != &"" and not by_id.has(pool.regen_stat):
			errors.append("pool '%s': unknown regen stat '%s'" % [pool.id, pool.regen_stat])
	return errors


static func _validate_default_from(def: StatDef, by_id: Dictionary[StringName, StatDef]) -> PackedStringArray:
	var seen: Dictionary[StringName, bool] = {def.id: true}
	var current := def
	while current.default_from != &"":
		if not by_id.has(current.default_from):
			return PackedStringArray(["stat '%s': default_from unknown stat '%s'" % [current.id, current.default_from]])
		if seen.has(current.default_from):
			return PackedStringArray(["stat '%s': default_from forms a cycle" % def.id])
		seen[current.default_from] = true
		current = by_id[current.default_from]
	return PackedStringArray()
