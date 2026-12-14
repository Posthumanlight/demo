class_name PrimaryAssignment
extends Resource
## Gives one side its primary objective.

@export var side: int = 1
@export var objective: ObjectiveDef


static func create(p_side: int, p_objective: ObjectiveDef) -> PrimaryAssignment:
	var a := PrimaryAssignment.new()
	a.side = p_side
	a.objective = p_objective
	return a
