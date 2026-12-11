class_name BattleUnit
extends RefCounted
## A stack taking part in a battle. Position changes only through BattleState.move_unit;
## stats change only through StatChangeService (after construction).

var id: int
var type: UnitType
var side: int
var anchor: Vector2i
var stats: StatBlock
var health: StackHealth
var pools: UnitPools
## Effective tags: the type's (expanded) plus runtime grants (docs/design/tags.md §3.1).
var tags: UnitTags


func _init(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, p_stats: StatBlock,
		p_health: StackHealth, p_pools: UnitPools, p_tags: UnitTags) -> void:
	id = p_id
	type = p_type
	side = p_side
	anchor = p_anchor
	stats = p_stats
	health = p_health
	pools = p_pools
	tags = p_tags


## Builds a unit of `count` creatures with fresh stats, tags, health and pools. The type's passive
## abilities are installed first, so starting HP and pool maximums include their modifiers.
static func create(p_id: int, p_type: UnitType, p_side: int, p_anchor: Vector2i, count: int,
		stat_registry: StatRegistry, tag_registry: TagRegistry) -> BattleUnit:
	var block := StatBlock.new(stat_registry, p_type.base_stats)
	var unit_tags := UnitTags.new(tag_registry, p_type.effective_tags)
	PassiveAbilities.install(p_type.abilities, block, unit_tags)
	return BattleUnit.new(p_id, p_type, p_side, p_anchor, block,
		StackHealth.new(count, block.value(StatIds.HP)), UnitPools.new(stat_registry, block), unit_tags)


func is_dead() -> bool:
	return health.is_dead()


## Footprint size (not modifiable, so taken from the compiled type: no stat lookup on hot paths).
func size() -> int:
	return type.size


func cells() -> Array[Vector2i]:
	return Footprint.cells(anchor, size())


## Tag carrier: answers from the effective set (type tags expanded + runtime grants).
func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func movement_mode() -> StringName:
	return type.movement_mode


func display_name() -> String:
	return type.display_name


func move_budget() -> int:
	return GridMath.tiles_to_budget(stats.value(StatIds.MOVEMENT))
