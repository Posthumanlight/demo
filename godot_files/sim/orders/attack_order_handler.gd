class_name AttackOrderHandler
extends BattleOrderHandler
## Authoritative validation and resolution of attack orders (docs/design/attacks-and-damage.md §1).
## Legality comes from AttackTargeting, damage from DamageService: this class only wires them.
## Turn rules (active unit, action available) are checked by BattleEngine from turn_cost().

const Code = OrderResult.Code

var _damage: DamageService


func _init(damage: DamageService) -> void:
	_damage = damage


func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var attack := order as AttackOrder
	var attacker := state.unit(attack.unit_id)
	if attacker == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no unit %d" % attack.unit_id)
	return AttackTargeting.check(state, attacker, state.unit(attack.target_id), BasicAttack.profile_for(attacker))


## The attack's flags (consumes_action, ends_turn) come from its profile, the one place they are defined.
func turn_cost(state: BattleState, order: BattleOrder) -> TurnCost:
	var attacker := state.unit((order as AttackOrder).unit_id)
	if attacker == null:
		return TurnCost.new()
	var profile := BasicAttack.profile_for(attacker)
	return TurnCost.new(false, profile.consumes_action, profile.ends_turn)


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var result := validate(state, order)
	if not result.is_ok():
		return result
	var attack := order as AttackOrder
	var attacker := state.unit(attack.unit_id)
	var target := state.unit(attack.target_id)
	var profile := BasicAttack.profile_for(attacker)
	var events: Array[BattleEvent] = [AttackEvent.new(attacker.id, target.id, profile.is_melee)]
	events.append_array(_damage.deal(state, DamageRequest.for_attack(attacker, target, profile)))
	return OrderResult.ok(events)
