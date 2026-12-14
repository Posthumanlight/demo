class_name CooldownCost
extends AbilityCost
## After use the ability is unusable on the owner's next `turns` turns (abilities.md §4).

@export var turns: int = 1


func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	if turns < 1:
		return PackedStringArray(["cooldown must be at least 1 turn"])
	return PackedStringArray()


## One cooldown per ability (a second would only overwrite the first).
func resource_key() -> String:
	return "the cooldown"


func check(_state: RefCounted, user: RefCounted, ability_id: StringName) -> OrderResult:
	var left := (user as BattleActor).abilities_state.cooldown(ability_id)
	if left > 0:
		return OrderResult.fail(OrderResult.Code.ON_COOLDOWN, "%s is on cooldown (%d turns)" % [ability_id, left])
	return OrderResult.ok()


## Set to turns + 1: the owner's next turn start ticks it once, so it blocks `turns` of the owner's turns.
func pay(_state: RefCounted, user: RefCounted, ability_id: StringName) -> Array[BattleEvent]:
	(user as BattleActor).abilities_state.start_cooldown(ability_id, turns + 1)
	return []
