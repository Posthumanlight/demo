class_name UseAbilityHandler
extends BattleOrderHandler
## Use-ability orders (docs/design/abilities.md §3.1). All rules live in AbilityService; this class only
## delegates, so validation is defined once. Turn rules (active actor, action left) are BattleEngine's, from
## turn_cost().

var _abilities: AbilityService


func _init(abilities: AbilityService) -> void:
	_abilities = abilities


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	return _abilities.validate(state, order as UseAbilityOrder)


## The ability's flags: consumes_action, ends_turn (never the move). Nothing for an unknown ability (it fails
## validation anyway).
func turn_cost(state: BattleState, order: BattleOrder) -> TurnCost:
	var use := order as UseAbilityOrder
	var ability := _abilities.find(state.actor(use.actor), use.ability_id)
	return _abilities.turn_cost(ability) if ability != null else TurnCost.new()


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var result := validate(state, order)
	if not result.is_ok():
		return result
	return OrderResult.ok(_abilities.resolve(state, order as UseAbilityOrder))
