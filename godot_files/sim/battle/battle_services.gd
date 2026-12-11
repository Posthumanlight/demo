class_name BattleServices
extends RefCounted
## The stateless battle services, wired together once. Composition roots (client
## scenes, server, tests) create this instead of assembling the pieces themselves.
## Orders go through `engine` (turn rules and triggers included); `processor` is the bare dispatcher behind it.
## Code-registered trigger rules (listeners, damage hooks) go on `code_triggers`.

var rules: RulesData
var rules_factory: MovementRulesFactory
var pathfinder: Pathfinder
var processor: BattleOrderProcessor
var stat_changes: StatChangeService
var damage: DamageService
var victory: VictoryRules
var turns: TurnSequencer
var triggers: TriggerRegistry
var code_triggers: CodeTriggerProvider
var dispatcher: TriggerDispatcher
var engine: BattleEngine


## `p_rules` defaults to the shipped rules (RulesData.load_default()).
static func create_default(p_rules: RulesData = null) -> BattleServices:
	var s := BattleServices.new()
	s.rules = p_rules if p_rules else RulesData.load_default()
	s.rules_factory = MovementRulesFactory.new()
	s.pathfinder = Pathfinder.new(s.rules_factory)
	s.stat_changes = StatChangeService.new()
	s.code_triggers = CodeTriggerProvider.new()
	s.triggers = TriggerRegistry.new().register_provider(s.code_triggers)
	s.damage = DamageService.new(s.triggers)
	s.dispatcher = TriggerDispatcher.new(s.triggers, TriggerServices.new(s.damage, s.stat_changes))
	s.processor = BattleOrderProcessor.new() \
		.register(MoveOrder.TYPE, MoveOrderHandler.new(s.rules_factory)) \
		.register(AttackOrder.TYPE, AttackOrderHandler.new(s.damage)) \
		.register(EndTurnOrder.TYPE, EndTurnOrderHandler.new())
	s.victory = VictoryRules.new().register(LastAllianceStanding.new())
	s.turns = TurnSequencer.new(s.victory).register_start_step(EnergyRegenStep.new())
	s.engine = BattleEngine.new(s.processor, s.turns, s.dispatcher)
	return s
