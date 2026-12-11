class_name ActorParts
extends RefCounted
## The freshly built parts of an actor (stat block, effective tags, pools), shared by BattleUnit.create and
## BattleCommander.create. The type's passive abilities are installed before the pools are built, so the
## starting pools (and a unit's starting HP, built by the caller from `stats`) include their modifiers.
## Works on the parts rather than BattleActor, so the actor scripts don't form a cycle.

var stats: StatBlock
var tags: ActorTags
var pools: ActorPools


func _init(p_stats: StatBlock, p_tags: ActorTags, p_pools: ActorPools) -> void:
	stats = p_stats
	tags = p_tags
	pools = p_pools


## `stat_registry` must be the one `type` was compiled against (unit or commander catalog).
static func build(type: ActorType, stat_registry: StatRegistry, tag_registry: TagRegistry) -> ActorParts:
	var block := StatBlock.new(stat_registry, type.base_stats)
	var actor_tags := ActorTags.new(tag_registry, type.effective_tags)
	PassiveAbilities.install(type.abilities, block, actor_tags)
	return ActorParts.new(block, actor_tags, ActorPools.new(stat_registry, block))
