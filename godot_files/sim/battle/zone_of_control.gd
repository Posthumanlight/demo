class_name ZoneOfControl
extends RefCounted
## Zone of control query (docs/design/combat-map.md §8).
## Status: computed and displayed only. No movement rule uses it yet; the future
## rule will plug into MovementRule.ends_movement via MovementRulesFactory.register_rule.


## Cells inside the ZoC of any unit hostile to `side`, clipped to the board.
static func cells_for(state: BattleState, side: int) -> Dictionary[Vector2i, bool]:
	var zoc: Dictionary[Vector2i, bool] = {}
	for unit in state.sorted_units():
		if not state.relations.is_hostile(side, unit.side):
			continue
		for cell in Footprint.ring(unit.anchor, unit.size()):
			if state.grid.in_bounds(cell):
				zoc[cell] = true
	return zoc
