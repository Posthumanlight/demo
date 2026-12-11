class_name AttackOrderHandler
extends BattleOrderHandler
## Authoritative validation and resolution of attack orders (docs/design/attacks-and-damage.md §1, §1.1).
## Legality comes from AttackTargeting (and, for a move-then-attack, the move handler's path validation),
## damage from DamageService: this class only wires them.
## Turn rules (active unit, move / action available) are checked by BattleEngine from turn_cost().

const Code = OrderResult.Code

var _damage: DamageService
var _moves: MoveOrderHandler


func _init(damage: DamageService, moves: MoveOrderHandler) -> void:
	_damage = damage
	_moves = moves


## The whole order, before anything happens: the path (as a move order), then the target from the path's
## last anchor (or from where the attacker stands).
func validate(state: BattleState, order: BattleOrder) -> OrderResult:
	var attack := order as AttackOrder
	var attacker := state.unit(attack.unit_id)
	if attacker == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no unit %d" % attack.unit_id)
	var from := attacker.anchor
	if attack.has_path():
		var move := _moves.validate(state, _move_stage(attack))
		if not move.is_ok():
			return move
		from = attack.path.back()
	return AttackTargeting.check(state, attacker, state.unit(attack.target_id), BasicAttack.profile_for(attacker),
		from)


## The attack's flags (consumes_action, ends_turn) come from its profile, the one place they are defined;
## a path also uses the turn's move.
func turn_cost(state: BattleState, order: BattleOrder) -> TurnCost:
	var attack := order as AttackOrder
	var attacker := state.unit(attack.unit_id)
	if attacker == null:
		return TurnCost.new()
	var profile := BasicAttack.profile_for(attacker)
	return TurnCost.new(attack.has_path(), profile.consumes_action, profile.ends_turn)


## A path splits the order into the move, then the attack from where the move ended.
func stages(_state: BattleState, order: BattleOrder) -> Array[BattleOrder]:
	var attack := order as AttackOrder
	if not attack.has_path():
		return [order]
	return [_move_stage(attack), AttackOrder.new(attack.unit_id, attack.target_id)]


func apply(state: BattleState, order: BattleOrder) -> OrderResult:
	var attack := order as AttackOrder
	if attack.has_path():
		return OrderResult.fail(Code.UNSUPPORTED_ORDER, "a move-then-attack resolves in stages (BattleOrderProcessor)")
	var result := validate(state, order)
	if not result.is_ok():
		return result
	var attacker := state.unit(attack.unit_id)
	var target := state.unit(attack.target_id)
	var profile := BasicAttack.profile_for(attacker)
	var events: Array[BattleEvent] = [AttackEvent.new(attacker.id, target.id, profile.is_melee)]
	events.append_array(_damage.deal(state, DamageRequest.for_attack(attacker, target, profile)))
	return OrderResult.ok(events)


static func _move_stage(attack: AttackOrder) -> MoveOrder:
	return MoveOrder.new(attack.unit_id, attack.path)
