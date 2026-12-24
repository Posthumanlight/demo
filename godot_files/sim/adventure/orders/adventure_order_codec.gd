class_name AdventureOrderCodec
extends RefCounted
## The decoder table for every AdventureOrder type. Register each new order here (test_adventure_codecs.gd fails if one is
## missing).


static func create_default() -> SimTypeCodec:
	return SimTypeCodec.new(AdventureOrder.VERSION) \
		.register(MoveHeroOrder.TYPE, func(d: Dictionary) -> AdventureOrder: return MoveHeroOrder.from_dict(d))
