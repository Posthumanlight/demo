class_name MovementRule
extends RefCounted
## One movement rule (docs/design/combat-map.md §6–§8). Every hook has a
## permissive default, so a rule overrides only the hooks it cares about.
## Rules are combined by MovementRuleSet and chosen per unit by MovementRulesFactory.

const BLOCKED := -1


## Transforms the running cost of stepping from `from` to `to`, or returns BLOCKED.
## `cost` is never BLOCKED when this is called.
func step_cost(_ctx: MoveContext, _from: Vector2i, _to: Vector2i, cost: int) -> int:
	return cost


## Whether the unit may end its move with its anchor here.
func can_stop(_ctx: MoveContext, _anchor: Vector2i) -> bool:
	return true


## Whether arriving at this anchor ends the move (e.g. entering enemy ZoC).
## Not evaluated for the unit's starting anchor.
func ends_movement(_ctx: MoveContext, _anchor: Vector2i) -> bool:
	return false
