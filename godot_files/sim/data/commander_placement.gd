class_name CommanderPlacement
extends Resource
## A side's commander at the start of a scenario (docs/design/commanders-in-battle.md).
## Commanders have no position on the grid.

@export var side: int = 1
@export var commander: CommanderDef


static func create(p_side: int, p_commander: CommanderDef) -> CommanderPlacement:
	var p := CommanderPlacement.new()
	p.side = p_side
	p.commander = p_commander
	return p
