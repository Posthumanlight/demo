class_name BattleServices
extends RefCounted
## The stateless battle services, wired together once. Composition roots (client
## scenes, server, tests) create this instead of assembling the pieces themselves.

var rules: RulesData
var rules_factory: MovementRulesFactory
var pathfinder: Pathfinder
var processor: BattleOrderProcessor
var stat_changes: StatChangeService
var damage: DamageService


## `p_rules` defaults to the shipped rules (RulesData.load_default()).
static func create_default(p_rules: RulesData = null) -> BattleServices:
	var s := BattleServices.new()
	s.rules = p_rules if p_rules else RulesData.load_default()
	s.rules_factory = MovementRulesFactory.new()
	s.pathfinder = Pathfinder.new(s.rules_factory)
	s.stat_changes = StatChangeService.new()
	s.damage = DamageService.new()
	s.processor = BattleOrderProcessor.new() \
		.register(MoveOrder.TYPE, MoveOrderHandler.new(s.rules_factory)) \
		.register(AttackOrder.TYPE, AttackOrderHandler.new(s.damage))
	return s
