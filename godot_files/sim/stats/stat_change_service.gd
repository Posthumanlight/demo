class_name StatChangeService
extends RefCounted
## The single way game code changes a unit's stats (docs/design/units-and-stats.md §3).
## Applies the change, runs the consequences of each changed stat and reports what changed as
## events. Consequences:
##   - a pool whose max_stat changed is clamped (generic, from the unit's own pools);
##   - handlers registered per stat id (max HP -> health shift is built in).
## The service holds no stat registry: stat indices are always resolved through the unit's own
## StatBlock registry (and the battle's rules), so it works with any catalog.
##
## Handlers: Callable(unit: BattleUnit, old_value: int, new_value: int) -> void

var _handlers: Dictionary[StringName, Array] = {}


func _init() -> void:
	register_handler(StatIds.HP, func(unit: BattleUnit, old_value: int, new_value: int) -> void:
		unit.health.on_max_hp_changed(old_value, new_value))


func register_handler(stat_id: StringName, handler: Callable) -> void:
	if not _handlers.has(stat_id):
		_handlers[stat_id] = []
	_handlers[stat_id].append(handler)


## Turns modifier data into a runtime modifier for this battle (its rules, its next application order).
func new_modifier(state: BattleState, def: StatModifierDef, source: StringName,
		condition: StatCondition = null) -> StatModifier:
	return def.to_runtime(state.rules.stats, source, state.next_modifier_order(), condition)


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
	var registry := unit.stats.registry()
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
		var stat_id := registry.def_at(i).id
		ids.append(stat_id)
		old_values.append(before[i])
		new_values.append(after)
		_apply_consequences(unit, stat_id, before[i], after)

	var events: Array[BattleEvent] = []
	if not ids.is_empty():
		events.append(UnitStatsChangedEvent.new(unit.id, ids, old_values, new_values))
	if Vector2i(unit.health.count, unit.health.top_hp) != health_before:
		events.append(UnitHealthChangedEvent.new(unit.id, unit.health.count, unit.health.top_hp))
	return events


func _apply_consequences(unit: BattleUnit, stat_id: StringName, old_value: int, new_value: int) -> void:
	for pool in unit.pools.capped_by(stat_id):
		pool.on_max_changed(old_value, new_value)
	for handler: Callable in _handlers.get(stat_id, []):
		handler.call(unit, old_value, new_value)


func _snapshot(stats: StatBlock) -> PackedInt32Array:
	var count := stats.registry().size()
	var values := PackedInt32Array()
	values.resize(count)
	for i in count:
		values[i] = stats.value_at(i)
	return values
