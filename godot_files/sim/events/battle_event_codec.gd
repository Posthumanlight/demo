class_name BattleEventCodec
extends RefCounted
## The decoder table for every BattleEvent type. Register each new event here
## (test_codecs.gd fails if a BattleEvent subclass is missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(BattleEvent.VERSION) \
		.register(UnitMovedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitMovedEvent.from_dict(d)) \
		.register(UnitStatsChangedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitStatsChangedEvent.from_dict(d)) \
		.register(UnitHealthChangedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitHealthChangedEvent.from_dict(d)) \
		.register(AttackEvent.TYPE, func(d: Dictionary) -> BattleEvent: return AttackEvent.from_dict(d)) \
		.register(DamageDealtEvent.TYPE, func(d: Dictionary) -> BattleEvent: return DamageDealtEvent.from_dict(d)) \
		.register(UnitDiedEvent.TYPE, func(d: Dictionary) -> BattleEvent: return UnitDiedEvent.from_dict(d))
