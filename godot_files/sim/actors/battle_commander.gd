class_name BattleCommander
extends BattleActor
## A side's commander in battle (docs/design/commanders-in-battle.md). It has no position, footprint or HP.
## Its stats come from the commander catalog (RulesData.commander_stats); its pools include the side-wide
## Tactics Points, capped by its own max_tactics_points.

var type: CommanderType


func _init(p_id: int, p_type: CommanderType, p_side: int, p_parts: ActorParts) -> void:
	super(p_id, p_side, p_parts)
	type = p_type


## Builds a commander with fresh stats, tags and pools. Its passive abilities are installed first, so the
## pools start full at their modified maximums.
static func create(p_id: int, p_type: CommanderType, p_side: int, stat_registry: StatRegistry,
		tag_registry: TagRegistry) -> BattleCommander:
	return new(p_id, p_type, p_side, ActorParts.build(p_type, stat_registry, tag_registry))


func speed() -> int:
	return stats.value(CommanderStatIds.SPEED)


func actions_per_turn() -> int:
	return stats.value(CommanderStatIds.ACTIONS_PER_TURN)


func actor_type() -> ActorType:
	return type


func is_commander() -> bool:
	return true


## The side's Tactics Points pool.
func tactics_points() -> ResourcePool:
	return pools.pool(CommanderStatIds.TACTICS_POINTS)
