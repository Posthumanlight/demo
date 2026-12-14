class_name AbilityService
extends RefCounted
## The one place active abilities are validated and resolved (docs/design/abilities.md §3.1). Stateless;
## lives in BattleServices. UseAbilityHandler delegates to it, and the client and AI preview through it.
##   validate: check_usable (the ability exists, the user's own and active, then EVERY cost's check), then the
##             targeting, then every operation's check_target for every affected unit;
##   resolve:  pay every cost, announce ability_used, then each operation over the affected units in order.
## The turn cost is the engine's (TurnState.check_affordable(turn_cost(ability))): check_usable plus that is
## "usable now, whatever it is aimed at" (the HUD's buttons).
## Costs are all checked before any is paid (AbilityCost.pay is not transactional), so a rejected ability
## changes nothing. The turn cost (action, ends_turn) is checked and paid by BattleEngine from turn_cost.

const Code = OrderResult.Code

var _damage: DamageService
var _stat_changes: StatChangeService


func _init(damage: DamageService, stat_changes: StatChangeService) -> void:
	_damage = damage
	_stat_changes = stat_changes


## The user's own active ability with this id (from its compiled type), or null.
func find(user: BattleActor, ability_id: StringName) -> AbilityDef:
	if user == null:
		return null
	for ability in user.actor_type().abilities:
		if ability.id == ability_id and ability.is_active():
			return ability
	return null


func validate(state: BattleState, order: UseAbilityOrder) -> OrderResult:
	var user := state.actor(order.actor)
	if user == null:
		return OrderResult.fail(Code.UNKNOWN_UNIT, "no actor %d" % order.actor)
	var ability := find(user, order.ability_id)
	if ability == null:
		return OrderResult.fail(Code.UNKNOWN_ABILITY, "actor %d has no active ability '%s'" % [user.id, order.ability_id])
	var usable := check_usable(state, user, ability)
	if not usable.is_ok():
		return usable
	var aimed := ability.targeting.check(state, user, order.target)
	if not aimed.is_ok():
		return aimed
	var ctx := _context(state, user, ability, order.target)
	for unit: BattleUnit in ability.targeting.affected(state, user, order.target):
		for op in ability.operations:
			var acts := op.check_target(ctx, unit)
			if not acts.is_ok():
				return acts
	return OrderResult.ok()


## Can `user` use `ability` now, whatever it is aimed at? The ability must be the user's own active ability
## and every cost payable (NOT_ENOUGH_RESOURCE, ON_COOLDOWN). The turn cost (action) is not checked here:
## TurnState.check_affordable(turn_cost(ability)) does that, as BattleEngine does for every order.
func check_usable(state: BattleState, user: BattleActor, ability: AbilityDef) -> OrderResult:
	if user == null or ability == null or find(user, ability.id) != ability:
		var what := "nothing" if ability == null else "'%s'" % ability.id
		return OrderResult.fail(Code.UNKNOWN_ABILITY, "the actor has no active ability %s" % what)
	for cost in ability.costs:
		var paid := cost.check(state, user, ability.id)
		if not paid.is_ok():
			return paid
	return OrderResult.ok()


func turn_cost(ability: AbilityDef) -> TurnCost:
	return TurnCost.new(false, ability.consumes_action, ability.ends_turn)


## Resolves a validated order (callers validate first; the handler re-validates). Events, in order: the
## costs' (pool changes), ability_used, then each operation's for each affected unit.
func resolve(state: BattleState, order: UseAbilityOrder) -> Array[BattleEvent]:
	var user := state.actor(order.actor)
	var ability := find(user, order.ability_id)
	var ctx := _context(state, user, ability, order.target)
	# Who is affected, and the area covered, are fixed before anything changes (abilities.md §3.1 step 3).
	var affected := ability.targeting.affected(state, user, order.target)
	var area_cells := ability.targeting.area_cells(state, user, order.target)
	var events: Array[BattleEvent] = []
	for cost in ability.costs:
		events.append_array(cost.pay(state, user, ability.id))
	events.append(AbilityUsedEvent.new(user.id, ability.id, order.target, _ids(affected), area_cells))
	for op in ability.operations:
		for unit: BattleUnit in affected:
			events.append_array(op.apply(ctx, unit))
	return events


## What `order` would do, without changing anything.
func preview(state: BattleState, order: UseAbilityOrder) -> AbilityPreview:
	var p := AbilityPreview.new()
	p.result = validate(state, order)
	if not p.result.is_ok():
		return p
	var user := state.actor(order.actor)
	var ability := find(user, order.ability_id)
	var ctx := _context(state, user, ability, order.target)
	var affected := ability.targeting.affected(state, user, order.target)
	p.area_cells = ability.targeting.area_cells(state, user, order.target)
	p.affected_ids = _ids(affected)
	for unit: BattleUnit in affected:
		for op in ability.operations:
			var damage := op.preview_damage(ctx, unit)
			if damage != null:
				p.damage[unit.id] = damage
				break
	return p


## A fresh context per use. Its services carry this service as `abilities`; nothing keeps the context, so no
## reference cycle outlives the call.
func _context(state: BattleState, user: BattleActor, ability: AbilityDef, target: AbilityTarget) -> AbilityContext:
	return AbilityContext.new(state, user, ability, target, TriggerServices.new(_damage, _stat_changes, self))


static func _ids(units: Array) -> Array[int]:
	var ids: Array[int] = []
	for unit: BattleUnit in units:
		ids.append(unit.id)
	return ids
