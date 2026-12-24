class_name AdventureEventCodec
extends RefCounted
## The decoder table for every AdventureEvent type. Register each new event here (test_adventure_codecs.gd fails if one is
## missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(AdventureEvent.VERSION) \
		.register(HeroMovedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return HeroMovedEvent.from_dict(d)) \
		.register(GuardMetEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return GuardMetEvent.from_dict(d)) \
		.register(GuardBeatenEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return GuardBeatenEvent.from_dict(d)) \
		.register(HeroesMetEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return HeroesMetEvent.from_dict(d)) \
		.register(ResourceGainedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return ResourceGainedEvent.from_dict(d)) \
		.register(ObjectTakenEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return ObjectTakenEvent.from_dict(d)) \
		.register(SiteClaimedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return SiteClaimedEvent.from_dict(d)) \
		.register(ScreenOpenedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return ScreenOpenedEvent.from_dict(d)) \
		.register(IncomePaidEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return IncomePaidEvent.from_dict(d))
