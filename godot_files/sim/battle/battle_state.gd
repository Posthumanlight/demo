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
## The battle's trigger rules, as data (conditions-and-events.md §4.6); add them via
## BattleServices.trigger_kinds.install.
var triggers := BattleTriggers.new()
var occupancy := OccupancyMap.new()
var _units: Dictionary[int, BattleUnit] = {}
var _corpses: Dictionary[int, BattleUnit] = {}
var _commanders: Dictionary[int, BattleCommander] = {}
## Living units per side (a commander is in the battle only while its side has one).
var _living_by_side: Dictionary[int, int] = {}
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
	_living_by_side[new_unit.side] = _living_by_side.get(new_unit.side, 0) + 1


## The living unit with this id, or null.
func unit(id: int) -> BattleUnit:
	return _units.get(id)


## A dead stack leaves the grid at once and becomes a corpse record (attacks-and-damage.md §6).
func kill_unit(dead: BattleUnit) -> void:
	if not _units.has(dead.id):
		return
	occupancy.remove(dead)
	_units.erase(dead.id)
	_living_by_side[dead.side] = _living_by_side.get(dead.side, 0) - 1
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


func add_commander(c: BattleCommander) -> void:
	_commanders[c.id] = c


## The commander with this id, in the battle or not, or null.
func commander(id: int) -> BattleCommander:
	return _commanders.get(id)


## The side's commander, in the battle or not, or null if it has none.
func commander_of(side: int) -> BattleCommander:
	for id in _sorted_commander_ids():
		if _commanders[id].side == side:
			return _commanders[id]
	return null


## True while the side has a living unit. A commander is in the battle only while its side is.
func side_in_battle(side: int) -> bool:
	return _living_by_side.get(side, 0) > 0


## The living unit with this id, or the commander with this id if its side is still in the battle.
func actor(id: int) -> BattleActor:
	var u: BattleUnit = _units.get(id)
	if u != null:
		return u
	var c: BattleCommander = _commanders.get(id)
	if c != null and side_in_battle(c.side):
		return c
	return null


## Every actor that actor() would return, by id.
func sorted_actors() -> Array[BattleActor]:
	var ids: Array[int] = []
	ids.assign(_units.keys())
	ids.append_array(_commanders.keys())
	ids.sort()
	var out: Array[BattleActor] = []
	for id in ids:
		var a := actor(id)
		if a != null:
			out.append(a)
	return out


## The side commander's pool (e.g. Tactics Points), or null if the side has no commander or no such pool.
## Raw, like `commander_of`: it still returns the pool of a side that has left the battle; callers that care
## check `side_in_battle(side)`.
func side_pool(side: int, pool_id: StringName) -> ResourcePool:
	var c := commander_of(side)
	if c == null:
		return null
	return c.pools.pool(pool_id)


func _sorted_commander_ids() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(_commanders.keys())
	ids.sort()
	return ids


func move_unit(mover: BattleUnit, new_anchor: Vector2i) -> void:
	occupancy.move(mover, new_anchor)


## Battle-wide application counter for stat modifiers (fixes MULTIPLY/SET order deterministically).
func next_modifier_order() -> int:
	_modifier_order += 1
	return _modifier_order
