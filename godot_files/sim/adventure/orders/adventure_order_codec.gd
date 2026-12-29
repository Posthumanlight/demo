class_name AdventureOrderCodec
extends RefCounted
## The decoder table for every AdventureOrder type. Register each new order here (test_adventure_codecs.gd fails if one is
## missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(AdventureOrder.VERSION) \
		.register(MoveHeroOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return MoveHeroOrder.from_dict(d)) \
		.register(EndDayOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return EndDayOrder.from_dict(d)) \
		.register(VoteOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return VoteOrder.from_dict(d)) \
		.register(TradeOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return TradeOrder.from_dict(d)) \
		.register(HireOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return HireOrder.from_dict(d)) \
		.register(ChooseOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return ChooseOrder.from_dict(d)) \
		.register(LearnTalentOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return LearnTalentOrder.from_dict(d))
