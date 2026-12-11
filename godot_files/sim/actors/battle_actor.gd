class_name BattleActor
extends RefCounted
## Anything that takes turns in a battle (docs/design/commanders-in-battle.md): a unit stack (BattleUnit) or
## a commander (BattleCommander). Holds what both share: id, side, stats, pools and effective tags.
## Stats change only through StatChangeService (after construction).
## The base never references its subclasses (no script cycles: CLAUDE.md leak traps).

var id: int
var side: int
var stats: StatBlock
var pools: ActorPools
## Effective tags: the type's (expanded) plus runtime grants (docs/design/tags.md §3.1).
var tags: ActorTags
## Ability bookkeeping (cooldowns).
var abilities_state := ActorAbilityState.new()


func _init(p_id: int, p_side: int, p_parts: ActorParts) -> void:
	id = p_id
	side = p_side
	stats = p_parts.stats
	pools = p_parts.pools
	tags = p_parts.tags


## Tag carrier: answers from the effective set (type tags expanded + runtime grants).
func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


## Initiative for the turn order. Each kind reads its own catalog's speed stat.
func speed() -> int:
	push_error("BattleActor.speed() not overridden")
	return 0


## How many action-using orders the actor may submit per turn. Each kind reads its own catalog's stat.
func actions_per_turn() -> int:
	push_error("BattleActor.actions_per_turn() not overridden")
	return 1


## The compiled type this actor was built from.
func actor_type() -> ActorType:
	push_error("BattleActor.actor_type() not overridden")
	return null


func display_name() -> String:
	return actor_type().display_name


func is_commander() -> bool:
	return false
