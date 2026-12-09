class_name BattleServices
extends RefCounted
## The stateless battle services, wired together once. Composition roots (client
## scenes, server, tests) create this instead of assembling the pieces themselves.

var rules_factory: MovementRulesFactory
var pathfinder: Pathfinder
var processor: BattleOrderProcessor


static func create_default() -> BattleServices:
	var s := BattleServices.new()
	s.rules_factory = MovementRulesFactory.new()
	s.pathfinder = Pathfinder.new(s.rules_factory)
	s.processor = BattleOrderProcessor.new() \
		.register(MoveOrder.TYPE, MoveOrderHandler.new(s.rules_factory))
	return s
