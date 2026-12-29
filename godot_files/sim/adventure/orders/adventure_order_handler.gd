class_name AdventureOrderHandler
extends RefCounted
## The rules of one order type that changes the map. Registered on AdventureEngine, which also decides whose turn it is; the
## same handler runs a player's order on the private copy and again on the true map.


## Whether `player` may give this hero orders.
static func check_hero(state: AdventureState, player: int, hero_id: int) -> AdventureOrderResult:
	var hero := state.hero(hero_id)
	if hero == null:
		return AdventureOrderResult.fail(OrderResult.Code.UNKNOWN_HERO, "no hero %d" % hero_id)
	if hero.player != player:
		return AdventureOrderResult.fail(OrderResult.Code.NOT_YOUR_HERO, "hero %d belongs to player %d" % [hero_id, hero.player])
	return AdventureOrderResult.ok()


## Never changes the state.
func validate(_state: AdventureState, _order: AdventureOrder) -> AdventureOrderResult:
	push_error("%s must override validate()" % get_script().resource_path)
	assert(false)
	return null


## Expects an order that was just validated on this state.
func apply(_state: AdventureState, _order: AdventureOrder) -> Array[AdventureEvent]:
	push_error("%s must override apply()" % get_script().resource_path)
	assert(false)
	return []
