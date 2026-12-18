class_name BattleOrderCodec
extends RefCounted
## The decoder table for every BattleOrder type. Register each new order here
## (test_codecs.gd fails if a BattleOrder subclass is missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(BattleOrder.VERSION) \
		.register(MoveOrder.TYPE, func(d: Dictionary) -> BattleOrder: return MoveOrder.from_dict(d)) \
		.register(AttackOrder.TYPE, func(d: Dictionary) -> BattleOrder: return AttackOrder.from_dict(d)) \
		.register(EndTurnOrder.TYPE, func(d: Dictionary) -> BattleOrder: return EndTurnOrder.from_dict(d)) \
		.register(UseAbilityOrder.TYPE, func(d: Dictionary) -> BattleOrder: return UseAbilityOrder.from_dict(d)) \
		.register(RedeployOrder.TYPE, func(d: Dictionary) -> BattleOrder: return RedeployOrder.from_dict(d)) \
		.register(ConfirmDeploymentOrder.TYPE, func(d: Dictionary) -> BattleOrder: return ConfirmDeploymentOrder.from_dict(d))
