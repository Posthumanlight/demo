class_name StatBlock
extends RefCounted
## The stats of one stat holder (a battle actor: unit or commander; armies later): immutable base values
## plus sourced modifiers. Unconditional values are cached per stat and recomputed only when that
## stat's modifiers change. Game code changes stats through StatChangeService, not directly.

var _registry: StatRegistry
var _base := PackedInt32Array()
## Per stat index: Array[StatModifier], sorted by `order` (stable for equal orders).
var _mods: Array[Array] = []
var _cache := PackedInt32Array()
var _dirty := PackedByteArray()


func _init(registry: StatRegistry, base: PackedInt32Array) -> void:
	_registry = registry
	_base = base.duplicate()
	_cache.resize(base.size())
	_dirty.resize(base.size())
	_dirty.fill(1)
	for i in base.size():
		_mods.append([])


func registry() -> StatRegistry:
	return _registry


func base(id: StringName) -> int:
	return _base[_index(id)]


## Effective value without conditional modifiers (cached).
func value(id: StringName) -> int:
	return value_at(_index(id))


func value_at(index: int) -> int:
	if _dirty[index]:
		_cache[index] = StatCalculator.evaluate(_base[index], _active(index, null, false), _registry.def_at(index))
		_dirty[index] = 0
	return _cache[index]


## Effective value in an interaction: conditional modifiers count if their condition holds. Not cached.
## `trace` (optional) records every contribution.
func value_in(id: StringName, context: ConditionContext, trace: ValueTrace = null) -> int:
	var i := _index(id)
	return StatCalculator.evaluate(_base[i], _active(i, context, true), _registry.def_at(i), trace)


## Stack-scaled value for damage-like formulas (see StatCalculator.evaluate_scaled).
func scaled_value(id: StringName, count: int, context: ConditionContext = null, trace: ValueTrace = null) -> int:
	var i := _index(id)
	return StatCalculator.evaluate_scaled(_base[i], count, _active(i, context, context != null),
		_registry.def_at(i), trace)


## Copy of the modifiers on a stat, in evaluation order (for UI breakdowns).
func modifiers_of(id: StringName) -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	out.assign(_mods[_index(id)])
	return out


## Returns false (and changes nothing) for non-modifiable stats.
func add_modifier(mod: StatModifier) -> bool:
	if not _registry.def_at(mod.stat_index).modifiable:
		return false
	var list: Array = _mods[mod.stat_index]
	var at := list.size()
	while at > 0 and (list[at - 1] as StatModifier).order > mod.order:
		at -= 1
	list.insert(at, mod)
	_dirty[mod.stat_index] = 1
	return true


func remove_modifier(mod: StatModifier) -> bool:
	var list: Array = _mods[mod.stat_index]
	var at := list.find(mod)
	if at == -1:
		return false
	list.remove_at(at)
	_dirty[mod.stat_index] = 1
	return true


## Removes every modifier from `source`; returns the indices of the stats that had any.
func remove_by_source(source: StringName) -> PackedInt32Array:
	var touched := PackedInt32Array()
	for i in _mods.size():
		var list: Array = _mods[i]
		var kept := list.filter(func(m: StatModifier) -> bool: return m.source != source)
		if kept.size() != list.size():
			_mods[i] = kept
			_dirty[i] = 1
			touched.append(i)
	return touched


func _active(index: int, context: ConditionContext, with_conditional: bool) -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	for m: StatModifier in _mods[index]:
		if not m.is_conditional() or (with_conditional and m.applies(context)):
			out.append(m)
	return out


func _index(id: StringName) -> int:
	var i := _registry.index_of(id)
	if i == -1:
		push_error("unknown stat '%s'" % id)
		assert(false)
	return i
