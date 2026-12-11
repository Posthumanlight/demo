class_name AbilityTargeting
extends Resource
## What an active ability can be aimed at (docs/design/abilities.md §5). Abstract: UnitTargeting aims at a
## unit, CellTargeting at a cell with an area shape. Like Condition, targeting blocks are data and evaluator
## at once; they never change battle state.
## `state` is a BattleState and `user` a BattleActor (the unit or commander using the ability). They are typed
## RefCounted here because AbilityDef references this base, and BattleState/BattleActor reach AbilityDef
## (through ActorType): naming them here would make a script cycle (CLAUDE.md leak traps). The subclasses,
## which nothing in that graph references, cast them.

const Code = OrderResult.Code


## Can `user` aim the ability at `target`? Fails with UNKNOWN_TARGET, INVALID_TARGET, OUT_OF_RANGE,
## NO_LINE_OF_SIGHT or NO_FREE_SPACE. Commander users ignore range and line of sight.
func check(_state: RefCounted, _user: RefCounted, _target: AbilityTarget) -> OrderResult:
	push_error("AbilityTargeting.check() not overridden")
	return OrderResult.fail(Code.INVALID_TARGET, "abstract targeting")


## The BattleUnits the ability affects (a legal target assumed), ordered by distance from the area's origin,
## then by id (abilities.md §3.1 step 4).
func affected(_state: RefCounted, _user: RefCounted, _target: AbilityTarget) -> Array:
	push_error("AbilityTargeting.affected() not overridden")
	return []


## The cells to highlight for a preview of aiming at `target`.
func area_cells(_state: RefCounted, _user: RefCounted, _target: AbilityTarget) -> Array[Vector2i]:
	push_error("AbilityTargeting.area_cells() not overridden")
	return []


## Errors in the block's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
