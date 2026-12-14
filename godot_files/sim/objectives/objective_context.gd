class_name ObjectiveContext
extends RefCounted
## What an objective definition's evaluator methods see (ObjectiveDef: on_event, on_round_end, candidates,
## is_possible), plus the rule helpers the kinds share (kill credit, alliance ownership), so each kind stays a
## few lines. ObjectiveDef takes it as RefCounted to keep the script graph acyclic; the kinds cast it.
## Read-only for the definitions: only ObjectiveService changes the objective state.

var state: BattleState
var relations: SideRelations
var objectives: BattleObjectives


static func of(p_state: BattleState) -> ObjectiveContext:
	var ctx := new()
	ctx.state = p_state
	ctx.relations = p_state.relations
	ctx.objectives = p_state.objectives
	return ctx


## The side of a unit_died's killer: its unit (living or dead) or its commander; 0 for no killer.
func killer_side(event: UnitDiedEvent) -> int:
	if event.killer_id == UnitDiedEvent.NO_KILLER:
		return 0
	return state.side_of(event.killer_id)


## The destroyed stack when `side` gets the kill credit for it (objectives-and-victory.md §3): the killer belongs
## to `side` and the stack was hostile to `side`. Null otherwise (an ally's kill, friendly fire, no killer).
## The stack is normally a corpse; if an owned listener of the same unit_died revived it first (owned
## listeners run before the global objective listener), it is a living unit again and the kill still counts.
func credited_victim(event: UnitDiedEvent, side: int) -> BattleUnit:
	if side == 0 or killer_side(event) != side:
		return null
	var victim := state.corpse(event.unit_id)
	if victim == null:
		victim = state.unit(event.unit_id)
	if victim == null or not relations.is_hostile(victim.side, side):
		return null
	return victim


## The living stacks hostile to `side`, by ascending id (secondary candidates and is_possible, §3.3).
func hostile_units(side: int) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for unit in state.sorted_units():
		if relations.is_hostile(unit.side, side):
			out.append(unit)
	return out


## True when `side`'s alliance owns the site: its owner is `side` or one of its allies (§3.1).
func alliance_owns(site: SiteState, side: int) -> bool:
	return site.owner_side != 0 and relations.is_friendly(site.owner_side, side)


## How many sites `side`'s alliance owns.
func alliance_site_count(side: int) -> int:
	var count := 0
	for site in objectives.sorted_sites():
		if alliance_owns(site, side):
			count += 1
	return count
