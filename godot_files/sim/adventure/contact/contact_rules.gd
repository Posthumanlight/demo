class_name ContactRules
extends RefCounted
## The contact rules of the game, in the order they apply. The move handler and the route planner share one list.


static func create_default() -> Array[ContactRule]:
	return [GuardContact.new(AutoWinBattle.new()), HeroContact.new()]
