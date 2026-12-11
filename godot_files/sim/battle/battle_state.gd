class_name BattleState
extends RefCounted
## Aggregate root of a running battle. Created by BattleFactory; changed only by order handlers.
## Iterate units through sorted_unit_ids() / sorted_units() for determinism.
## Living units and dead ones (corpses) are kept apart: unit(), sorted_units() and the occupancy map
## see only living units, so no reader needs to filter out the dead.

var grid: BattleGrid
var relations: SideRelations
## The rules this battle was built with. Every unit's stat block uses rules.stats, so anything that
## resolves stat ids for this battle must use it too (never a separately loaded registry).
var rules: RulesData
## The battle's only random generator (saved with the state).
var random: BattleRandom
## Rounds, order and the active unit's turn (changed only by TurnSequencer / BattleEngine).
var turns: TurnState
## How the battle ended; null while it is running.
var outcome: BattleOutcome
var occupancy := OccupancyMap.new()
var _units: Dictionary[int, BattleUnit] = {}
var _corpses: Dictionary[int, BattleUnit] = {}
var _modifier_order := 0


func _init(p_grid: BattleGrid, p_relations: SideRelations, p_rules: RulesData,
		p_random: BattleRandom) -> void:
	grid = p_grid
	relations = p_relations
	rules = p_rules
	random = p_random
	turns = TurnState.new(relations.side_ids())


func is_over() -> bool:
	return outcome != null


func add_unit(new_unit: BattleUnit) -> void:
	_units[new_unit.id] = new_unit
	occupancy.place(new_unit)


## The living unit with this id, or null.
func unit(id: int) -> BattleUnit:
	return _units.get(id)


## A dead stack leaves the grid at once and becomes a corpse record (attacks-and-damage.md §6).
func kill_unit(dead: BattleUnit) -> void:
	if not _units.has(dead.id):
		return
	occupancy.remove(dead)
	_units.erase(dead.id)
	_corpses[dead.id] = dead


## The corpse of the dead unit with this id, or null.
func corpse(id: int) -> BattleUnit:
	return _corpses.get(id)


func sorted_corpses() -> Array[BattleUnit]:
	var ids: Array[int] = []
	ids.assign(_corpses.keys())
	ids.sort()
	var out: Array[BattleUnit] = []
	for id in ids:
		out.append(_corpses[id])
	return out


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


func move_unit(mover: BattleUnit, new_anchor: Vector2i) -> void:
	occupancy.move(mover, new_anchor)


## Battle-wide application counter for stat modifiers (fixes MULTIPLY/SET order deterministically).
func next_modifier_order() -> int:
	_modifier_order += 1
	return _modifier_order
