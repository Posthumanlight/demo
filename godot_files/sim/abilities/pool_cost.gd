class_name PoolCost
extends AbilityCost
## Spends `amount` from a pool (abilities.md §4): the user's own pool (OWN, e.g. a unit's energy) or its
## side's pool (SIDE, e.g. Tactics Points, held by the side's commander).

enum Scope { OWN, SIDE }

@export var pool: StringName
@export var amount: int = 1
@export var scope: Scope = Scope.OWN


func validate(stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	if pool == &"":
		errors.append("pool cost has no pool")
	elif scope == Scope.OWN and not _has_pool(stats):
		errors.append("pool cost uses unknown pool '%s'" % pool)
	if amount < 1:
		errors.append("pool cost amount must be at least 1")
	return errors


func validate_side_pools(side_stats: StatRegistry) -> PackedStringArray:
	if scope == Scope.SIDE and pool != &"" and not _has_pool(side_stats):
		return PackedStringArray(["side pool cost uses unknown pool '%s'" % pool])
	return PackedStringArray()


func resource_key() -> String:
	return "pool '%s' (%s)" % [pool, "own" if scope == Scope.OWN else "side"]


func _has_pool(stats: StatRegistry) -> bool:
	return stats.pools().any(func(p: PoolDef) -> bool: return p.id == pool)


## The actor whose pool pays: the user (OWN) or its side's commander (SIDE; null if the side has none).
func _holder(state: BattleState, user: BattleActor) -> BattleActor:
	if scope == Scope.OWN:
		return user
	return state.commander_of(user.side)


func check(state: RefCounted, user: RefCounted, _ability_id: StringName) -> OrderResult:
	var holder := _holder(state as BattleState, user as BattleActor)
	var p: ResourcePool = null if holder == null else holder.pools.pool(pool)
	if p == null or not p.can_spend(amount):
		return OrderResult.fail(OrderResult.Code.NOT_ENOUGH_RESOURCE, "not enough %s (%d needed)" % [pool, amount])
	return OrderResult.ok()


func pay(state: RefCounted, user: RefCounted, _ability_id: StringName) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var holder := _holder(state as BattleState, user as BattleActor)
	if holder == null:
		return events
	var p := holder.pools.pool(pool)
	if p == null or not p.spend(amount):
		return events
	events.append(UnitPoolChangedEvent.new(holder.id, pool, p.current))
	return events
