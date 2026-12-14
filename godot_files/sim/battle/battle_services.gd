class_name BattleServices
extends RefCounted
## The stateless battle services, wired together once. Composition roots (client
## scenes, server, tests) create this instead of assembling the pieces themselves.
## Orders go through `engine` (turn rules and triggers included); `processor` is the bare dispatcher behind it.
## Active abilities are validated, resolved and previewed by `abilities` (AbilityService).
## Trigger rules belong to each battle (state.triggers); what each rule kind does is registered on
## `trigger_kinds`, and rules are added with `trigger_kinds.install(state, spec)`.

var rules: RulesData
var rules_factory: MovementRulesFactory
var pathfinder: Pathfinder
var processor: BattleOrderProcessor
var stat_changes: StatChangeService
var damage: DamageService
var abilities: AbilityService
var victory: VictoryRules
var turns: TurnSequencer
var triggers: TriggerRegistry
var trigger_kinds: TriggerRuleKinds
var dispatcher: TriggerDispatcher
var engine: BattleEngine


## `p_rules` defaults to the shipped rules (RulesData.load_default()).
static func create_default(p_rules: RulesData = null) -> BattleServices:
	var s := BattleServices.new()
	s.rules = p_rules if p_rules else RulesData.load_default()
	s.rules_factory = MovementRulesFactory.new()
	s.pathfinder = Pathfinder.new(s.rules_factory)
	s.stat_changes = StatChangeService.new()
	s.trigger_kinds = TriggerRuleKinds.new()
	s.triggers = TriggerRegistry.new().register_provider(StateTriggerProvider.new(s.trigger_kinds))
	s.damage = DamageService.new(s.triggers)
	s.abilities = AbilityService.new(s.damage, s.stat_changes)
	s.dispatcher = TriggerDispatcher.new(s.triggers, TriggerServices.new(s.damage, s.stat_changes, s.abilities))
	var moves := MoveOrderHandler.new(s.rules_factory)
	s.processor = BattleOrderProcessor.new() \
		.register(MoveOrder.TYPE, moves) \
		.register(AttackOrder.TYPE, AttackOrderHandler.new(s.damage, moves)) \
		.register(EndTurnOrder.TYPE, EndTurnOrderHandler.new()) \
		.register(UseAbilityOrder.TYPE, UseAbilityHandler.new(s.abilities))
	s.victory = VictoryRules.new().register(LastAllianceStanding.new())
	s.turns = TurnSequencer.new(s.victory).register_start_step(AbilityCooldownStep.new()).register_start_step(EnergyRegenStep.new())
	s.engine = BattleEngine.new(s.processor, s.turns, s.dispatcher)
	return s
