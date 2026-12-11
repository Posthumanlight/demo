class_name ActorPools
extends RefCounted
## All resource pools of one stat holder (unit or commander), one per PoolDef in the catalog (catalog order).

var _pools: Array[ResourcePool] = []
var _by_id: Dictionary[StringName, ResourcePool] = {}


func _init(registry: StatRegistry, stats: StatBlock) -> void:
	for def in registry.pools():
		var pool := ResourcePool.new(def, stats)
		_pools.append(pool)
		_by_id[def.id] = pool


## The pool with this id, or null.
func pool(id: StringName) -> ResourcePool:
	return _by_id.get(id)


func all() -> Array[ResourcePool]:
	return _pools.duplicate()


## Pools whose maximum is the given stat.
func capped_by(stat_id: StringName) -> Array[ResourcePool]:
	var out: Array[ResourcePool] = []
	for p in _pools:
		if p.def.max_stat == stat_id:
			out.append(p)
	return out


func regen_all(stats: StatBlock) -> void:
	for p in _pools:
		p.regen(stats)
