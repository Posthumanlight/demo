class_name StatRegistry
extends RefCounted
## Runtime view of a validated StatCatalog: stat id <-> array index, and base-array construction.
## Immutable once built; shared by every StatBlock of the game.

var _defs: Array[StatDef] = []
var _index: Dictionary[StringName, int] = {}
var _pools: Array[PoolDef] = []
## Stat indices ordered so that every default_from source comes before its dependents.
var _build_order := PackedInt32Array()


## Validates the catalog and returns SimResult with a StatRegistry.
static func create(catalog: StatCatalog, required_stats: Array[StringName] = StatIds.REQUIRED,
		required_pools: Array[StringName] = []) -> SimResult:
	if catalog == null:
		return SimResult.fail(PackedStringArray(["no stat catalog"]))
	var errors := catalog.validate(required_stats, required_pools)
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(StatRegistry.new(catalog))


## Use create(); this assumes a valid catalog.
func _init(catalog: StatCatalog) -> void:
	_defs = catalog.stats.duplicate()
	_pools = catalog.pools.duplicate()
	for i in _defs.size():
		_index[_defs[i].id] = i
	_build_order = _dependency_order()


func size() -> int:
	return _defs.size()


func has(id: StringName) -> bool:
	return _index.has(id)


## Index of the stat, or -1 if unknown.
func index_of(id: StringName) -> int:
	return _index.get(id, -1)


func def_at(index: int) -> StatDef:
	return _defs[index]


func def_of(id: StringName) -> StatDef:
	return _defs[_index[id]]


func pools() -> Array[PoolDef]:
	return _pools.duplicate()


## Base values for every stat: explicit `values` (stat id -> int), else default_from, else default; clamped.
## Unknown ids in `values` are ignored here (UnitTypeCompiler reports them).
func build_base(values: Dictionary) -> PackedInt32Array:
	var base := PackedInt32Array()
	base.resize(_defs.size())
	for i in _build_order:
		var def := _defs[i]
		var value: int
		if values.has(def.id):
			value = values[def.id]
		elif def.default_from != &"":
			value = base[_index[def.default_from]]
		else:
			value = def.default_value
		base[i] = def.clamp_value(value)
	return base


func _dependency_order() -> PackedInt32Array:
	var order := PackedInt32Array()
	var placed: Dictionary[int, bool] = {}
	while order.size() < _defs.size():
		for i in _defs.size():
			if placed.has(i):
				continue
			var source := _defs[i].default_from
			if source == &"" or placed.has(_index[source]):
				order.append(i)
				placed[i] = true
	return order
