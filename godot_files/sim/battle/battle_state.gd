class_name BattleState
extends RefCounted
## Aggregate root of a running battle. Created by BattleFactory; changed only by order handlers.
## Iterate units through sorted_unit_ids() / sorted_units() for determinism.

var grid: BattleGrid
var relations: SideRelations
var occupancy := OccupancyMap.new()
var _units: Dictionary[int, BattleUnit] = {}
var _modifier_order := 0


func _init(p_grid: BattleGrid, p_relations: SideRelations) -> void:
	grid = p_grid
	relations = p_relations


func add_unit(unit: BattleUnit) -> void:
	_units[unit.id] = unit
	occupancy.place(unit)


## The unit with this id, or null.
func unit(id: int) -> BattleUnit:
	return _units.get(id)


func sorted_unit_ids() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(_units.keys())
	ids.sort()
	return ids


func sorted_units() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for id in sorted_unit_ids():
		out.append(_units[id])
	return out


func move_unit(unit: BattleUnit, new_anchor: Vector2i) -> void:
	occupancy.move(unit, new_anchor)


## Battle-wide application counter for stat modifiers (fixes MULTIPLY/SET order deterministically).
func next_modifier_order() -> int:
	_modifier_order += 1
	return _modifier_order
