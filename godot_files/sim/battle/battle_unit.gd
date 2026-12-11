class_name BattleUnit
extends BattleActor
## A stack taking part in a battle. Position changes only through BattleState.move_unit;
## stats change only through StatChangeService (after construction).

var type: UnitType
var anchor: Vector2i
var health: StackHealth


func _init(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, p_parts: ActorParts,
		p_health: StackHealth) -> void:
	super(p_id, p_side, p_parts)
	type = p_type
	anchor = p_anchor
	health = p_health


## Builds a unit of `count` creatures with fresh stats, tags, health and pools. The type's passive
## abilities are installed first (ActorParts), so starting HP and pool maximums include their modifiers.
static func create(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, count: int,
		stat_registry: StatRegistry, tag_registry: TagRegistry) -> BattleUnit:
	var parts := ActorParts.build(p_type, stat_registry, tag_registry)
	return new(p_id, p_type, p_side, p_anchor, parts,
		StackHealth.new(count, parts.stats.value(StatIds.HP)))


func speed() -> int:
	return stats.value(StatIds.SPEED)


func actions_per_turn() -> int:
	return stats.value(StatIds.ACTIONS_PER_TURN)


func actor_type() -> ActorType:
	return type


func is_dead() -> bool:
	return health.is_dead()


## Footprint size (not modifiable, so taken from the compiled type: no stat lookup on hot paths).
func size() -> int:
	return type.size


func cells() -> Array[Vector2i]:
	return Footprint.cells(anchor, size())


func movement_mode() -> StringName:
	return type.movement_mode


func move_budget() -> int:
	return GridMath.tiles_to_budget(stats.value(StatIds.MOVEMENT))
