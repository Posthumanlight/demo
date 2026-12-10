class_name StatChangeService
extends RefCounted
## The single way game code changes a unit's stats (docs/design/units-and-stats.md §3).
## Applies the change, runs the consequences registered per stat (max HP -> health shift,
## pool max -> pool clamp, ...) and reports what changed as events. New dependent behaviour is
## added with register_handler, never by special-casing here.
##
## Handlers: Callable(unit: BattleUnit, old_value: int, new_value: int) -> void

var _registry: StatRegistry
var _handlers: Dictionary[int, Array] = {}


func _init(registry: StatRegistry) -> void:
	_registry = registry
	register_handler(StatIds.HP, func(unit: BattleUnit, old_value: int, new_value: int) -> void:
		unit.health.on_max_hp_changed(old_value, new_value))
	for pool_def in registry.pools():
		var pool_id := pool_def.id
		register_handler(pool_def.max_stat, func(unit: BattleUnit, old_value: int, new_value: int) -> void:
			unit.pools.pool(pool_id).on_max_changed(old_value, new_value))


func register_handler(stat_id: StringName, handler: Callable) -> void:
	var index := _registry.index_of(stat_id)
	if not _handlers.has(index):
		_handlers[index] = []
	_handlers[index].append(handler)


## Turns modifier data into a runtime modifier with the battle's next application order.
func new_modifier(state: BattleState, def: StatModifierDef, source: StringName,
		condition: StatCondition = null) -> StatModifier:
	return def.to_runtime(_registry, source, state.next_modifier_order(), condition)


func add_modifier(unit: BattleUnit, mod: StatModifier) -> Array[BattleEvent]:
	return _change(unit, func() -> void: unit.stats.add_modifier(mod))


func add_modifiers(unit: BattleUnit, mods: Array[StatModifier]) -> Array[BattleEvent]:
	return _change(unit, func() -> void:
		for mod in mods:
			unit.stats.add_modifier(mod))


func remove_modifier(unit: BattleUnit, mod: StatModifier) -> Array[BattleEvent]:
	return _change(unit, func() -> void: unit.stats.remove_modifier(mod))


func remove_by_source(unit: BattleUnit, source: StringName) -> Array[BattleEvent]:
	return _change(unit, func() -> void: unit.stats.remove_by_source(source))


func _change(unit: BattleUnit, mutate: Callable) -> Array[BattleEvent]:
	var before := _snapshot(unit.stats)
	var health_before := Vector2i(unit.health.count, unit.health.top_hp)
	mutate.call()

	var ids: Array[StringName] = []
	var old_values := PackedInt32Array()
	var new_values := PackedInt32Array()
	for i in before.size():
		var after := unit.stats.value_at(i)
		if after == before[i]:
			continue
		ids.append(_registry.def_at(i).id)
		old_values.append(before[i])
		new_values.append(after)
		for handler: Callable in _handlers.get(i, []):
			handler.call(unit, before[i], after)

	var events: Array[BattleEvent] = []
	if not ids.is_empty():
		events.append(UnitStatsChangedEvent.new(unit.id, ids, old_values, new_values))
	if Vector2i(unit.health.count, unit.health.top_hp) != health_before:
		events.append(UnitHealthChangedEvent.new(unit.id, unit.health.count, unit.health.top_hp))
	return events


func _snapshot(stats: StatBlock) -> PackedInt32Array:
	var values := PackedInt32Array()
	values.resize(_registry.size())
	for i in _registry.size():
		values[i] = stats.value_at(i)
	return values
