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
		.register(IncomePaidEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return IncomePaidEvent.from_dict(d)) \
		.register(DayStartedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return DayStartedEvent.from_dict(d)) \
		.register(TurnModeChangedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return TurnModeChangedEvent.from_dict(d)) \
		.register(TurnsClashedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return TurnsClashedEvent.from_dict(d)) \
		.register(VoteCastEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return VoteCastEvent.from_dict(d)) \
		.register(ResourcesPaidEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return ResourcesPaidEvent.from_dict(d)) \
		.register(UnitsHiredEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return UnitsHiredEvent.from_dict(d)) \
		.register(ExperienceGainedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return ExperienceGainedEvent.from_dict(d)) \
		.register(HeroLevelledEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return HeroLevelledEvent.from_dict(d)) \
		.register(TalentLearnedEvent.TYPE, func(d: Dictionary) -> AdventureEvent: return TalentLearnedEvent.from_dict(d))
