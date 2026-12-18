class_name BattleEventCodec
extends RefCounted
## The decoder table for every BattleEvent type. Register each new event here
## (test_codecs.gd fails if a BattleEvent subclass is missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(BattleEvent.VERSION) \
		.with_finisher(func(event: Variant, d: Dictionary) -> void: BattleEvent.read_envelope(event, d)) \
		.register(UnitMovedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitMovedEvent.from_dict(d)) \
		.register(UnitStatsChangedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitStatsChangedEvent.from_dict(d)) \
		.register(UnitHealthChangedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitHealthChangedEvent.from_dict(d)) \
		.register(AttackEvent.TYPE, func(d: Dictionary) -> BattleEvent: return AttackEvent.from_dict(d)) \
		.register(DamageDealtEvent.TYPE, func(d: Dictionary) -> BattleEvent: return DamageDealtEvent.from_dict(d)) \
		.register(UnitDiedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitDiedEvent.from_dict(d)) \
		.register(BattleStartedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return BattleStartedEvent.from_dict(d)) \
		.register(RoundStartedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return RoundStartedEvent.from_dict(d)) \
		.register(RoundEndedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return RoundEndedEvent.from_dict(d)) \
		.register(TurnStartedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return TurnStartedEvent.from_dict(d)) \
		.register(TurnEndedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return TurnEndedEvent.from_dict(d)) \
		.register(BattleEndedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return BattleEndedEvent.from_dict(d)) \
		.register(UnitPoolChangedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitPoolChangedEvent.from_dict(d)) \
		.register(TriggerSkippedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return TriggerSkippedEvent.from_dict(d)) \
		.register(OrderInterruptedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return OrderInterruptedEvent.from_dict(d)) \
		.register(AbilityUsedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return AbilityUsedEvent.from_dict(d)) \
		.register(ExtraTurnGrantedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return ExtraTurnGrantedEvent.from_dict(d)) \
		.register(UnitRevivedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitRevivedEvent.from_dict(d)) \
		.register(SiteCapturedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return SiteCapturedEvent.from_dict(d)) \
		.register(VictoryPointsScoredEvent.TYPE, func(d: Dictionary) -> BattleEvent: return VictoryPointsScoredEvent.from_dict(d)) \
		.register(MissionDealtEvent.TYPE, func(d: Dictionary) -> BattleEvent: return MissionDealtEvent.from_dict(d)) \
		.register(MissionCompletedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return MissionCompletedEvent.from_dict(d)) \
		.register(MissionDiscardedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return MissionDiscardedEvent.from_dict(d)) \
		.register(UnitRedeployedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitRedeployedEvent.from_dict(d)) \
		.register(DeploymentTurnStartedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return DeploymentTurnStartedEvent.from_dict(d)) \
		.register(DeploymentConfirmedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return DeploymentConfirmedEvent.from_dict(d))
