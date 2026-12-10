class_name BattleUnit
extends RefCounted
## A stack taking part in a battle. Position changes only through BattleState.move_unit;
## stats change only through StatChangeService.

var id: int
var type: UnitType
var side: int
var anchor: Vector2i
var stats: StatBlock
var health: StackHealth
var pools: UnitPools


func _init(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, p_stats: StatBlock,
		p_health: StackHealth, p_pools: UnitPools) -> void:
	id = p_id
	type = p_type
	side = p_side
	anchor = p_anchor
	stats = p_stats
	health = p_health
	pools = p_pools


## Builds a unit of `count` creatures with fresh stats, health and pools.
static func create(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, count: int,
		registry: StatRegistry) -> BattleUnit:
	var block := StatBlock.new(registry, p_type.base_stats)
	return BattleUnit.new(p_id, p_type, p_side, p_anchor, block,
		StackHealth.new(count, block.value(StatIds.HP)), UnitPools.new(registry, block))


func is_dead() -> bool:
	return health.is_dead()


## Footprint size (not modifiable, so taken from the compiled type: no stat lookup on hot paths).
func size() -> int:
	return type.size


func cells() -> Array[Vector2i]:
	return Footprint.cells(anchor, size())


func has_tag(tag: StringName) -> bool:
	return type.has_tag(tag)


func movement_mode() -> StringName:
	return type.movement_mode


func display_name() -> String:
	return type.display_name


func move_budget() -> int:
	return GridMath.tiles_to_budget(stats.value(StatIds.MOVEMENT))
