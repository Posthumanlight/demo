class_name BattleServices
extends RefCounted
## The stateless battle services, wired together once. Composition roots (client
## scenes, server, tests) create this instead of assembling the pieces themselves.
## Orders go through `engine` (turn rules and triggers included); `processor` is the bare dispatcher behind it.
## Active abilities are validated, resolved and previewed by `abilities` (AbilityService).
## Objective play (sites, missions, VP) is `objectives` (ObjectiveService), reached through its trigger
## provider, battle-start step and round-end step.
## Trigger rules belong to each battle (state.triggers); what each rule kind does is registered on
## `trigger_kinds`, and rules are added with `trigger_kinds.install(state, spec)`.

var rules: RulesData
var rules_factory: MovementRulesFactory
var pathfinder: Pathfinder
var processor: BattleOrderProcessor
var stat_changes: StatChangeService
var damage: DamageService
var abilities: AbilityService
## The one writer of state.objectives (sites, missions, VP).
var objectives: ObjectiveService
var victory: VictoryRules
var turns: TurnSequencer
var triggers: TriggerRegistry
var trigger_kinds: TriggerRuleKinds
var dispatcher: TriggerDispatcher
var engine: BattleEngine
## The random combat map generator (procedural-battle-maps.md); it measures with `rules` and `pathfinder`.
var mapgen: MapGenerator


## `p_rules` defaults to the shipped rules (RulesData.load_default()).
static func create_default(p_rules: RulesData = null) -> BattleServices:
	var s := BattleServices.new()
	s.rules = p_rules if p_rules else RulesData.load_default()
	s.rules_factory = MovementRulesFactory.new()
	s.pathfinder = Pathfinder.new(s.rules_factory)
	s.stat_changes = StatChangeService.new()
	s.trigger_kinds = TriggerRuleKinds.new()
	s.objectives = ObjectiveService.new()
	s.triggers = TriggerRegistry.new().register_provider(StateTriggerProvider.new(s.trigger_kinds)) \
		.register_provider(ObjectiveTriggerProvider.new(s.objectives))
	s.damage = DamageService.new(s.triggers)
	s.abilities = AbilityService.new(s.damage, s.stat_changes)
	s.dispatcher = TriggerDispatcher.new(s.triggers, TriggerServices.new(s.damage, s.stat_changes, s.abilities))
	var moves := MoveOrderHandler.new(s.rules_factory)
	s.processor = BattleOrderProcessor.new() \
		.register(MoveOrder.TYPE, moves) \
		.register(AttackOrder.TYPE, AttackOrderHandler.new(s.damage, moves)) \
		.register(EndTurnOrder.TYPE, EndTurnOrderHandler.new()) \
		.register(UseAbilityOrder.TYPE, UseAbilityHandler.new(s.abilities)) \
		.register(RedeployOrder.TYPE, RedeployOrderHandler.new()) \
		.register(ConfirmDeploymentOrder.TYPE, ConfirmDeploymentHandler.new())
	s.victory = VictoryRules.new().register(LastAllianceStanding.new()) \
		.register(VictoryPointCap.new()).register(RoundLimit.new())
	s.turns = TurnSequencer.new(s.victory).register_start_step(AbilityCooldownStep.new()).register_start_step(EnergyRegenStep.new()) \
		.register_battle_start_step(ObjectiveStartStep.new(s.objectives)) \
		.register_round_end_step(ObjectiveRoundEndStep.new(s.objectives))
	s.engine = BattleEngine.new(s.processor, s.turns, s.dispatcher)
	s.mapgen = MapGenerator.new(s.rules, s.pathfinder)
	return s
