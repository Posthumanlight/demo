class_name TriggerRegistry
extends DamageHookSource
## Collects trigger rules from every provider, drops those that may not fire, and orders them
## (docs/design/conditions-and-events.md §4.2):
##   1. rules owned by the acting actor;
##   2. then other owners in the current round's order;
##   3. owners outside the round order, then global rules (no owner);
##   4. within that: provider registration order, then the rule's sequence.
## Rules of an owner that has left the battle (a dead unit, a commander whose side was wiped out) don't fire,
## except a unit's listeners on its own unit_died.

const _RANK_OUTSIDE_ORDER := 1_000_000
const _RANK_GLOBAL := 2_000_000

var _providers: Array[TriggerProvider] = []


func register_provider(provider: TriggerProvider) -> TriggerRegistry:
	_providers.append(provider)
	return self


## After-phase listeners for `event`, filtered and ordered.
func listeners_for(state: BattleState, event: BattleEvent) -> Array[TriggerListener]:
	var keyed: Array = []
	for p in _providers.size():
		for listener in _providers[p].listeners(state, event.event_type()):
			if _may_fire(state, listener, event):
				keyed.append([_rank(state, listener.owner_id), p, listener.sequence, listener])
	var out: Array[TriggerListener] = []
	for entry: Array in _sorted(keyed):
		out.append(entry[3])
	return out


## Before-phase damage hooks, filtered (owner still in the battle) and ordered.
func hooks_for(state: BattleState) -> Array[DamageHook]:
	var keyed: Array = []
	for p in _providers.size():
		for hook in _providers[p].hooks(state):
			if hook.is_global() or state.actor(hook.owner_id) != null:
				keyed.append([_rank(state, hook.owner_id), p, hook.sequence, hook])
	var out: Array[DamageHook] = []
	for entry: Array in _sorted(keyed):
		out.append(entry[3])
	return out


static func _may_fire(state: BattleState, rule: TriggerRule, event: BattleEvent) -> bool:
	if rule.is_global() or state.actor(rule.owner_id) != null:
		return true
	return event is UnitDiedEvent and (event as UnitDiedEvent).unit_id == rule.owner_id


static func _rank(state: BattleState, owner_id: int) -> int:
	if owner_id == TriggerRule.NO_OWNER:
		return _RANK_GLOBAL
	if state.turns.is_active(owner_id):
		return 0
	var position := state.turns.order.find(owner_id)
	return 1 + position if position >= 0 else _RANK_OUTSIDE_ORDER


## Sorts [rank, provider, sequence, rule] entries by their first three keys.
static func _sorted(keyed: Array) -> Array:
	keyed.sort_custom(func(a: Array, b: Array) -> bool:
		for i in 3:
			if a[i] != b[i]:
				return a[i] < b[i]
		return false)
	return keyed
