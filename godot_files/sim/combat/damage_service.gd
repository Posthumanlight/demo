class_name DamageService
extends RefCounted
## The only code that removes HP from units (docs/design/attacks-and-damage.md §4–§6).
## Rolls the crit with the battle's generator, runs DamageCalculator (with the battle's before-phase damage
## hooks), applies the result to the target's stack and handles death. Stateless; lives in BattleServices.
## After-phase reactions are not its business: the events it returns go through TriggerDispatcher.
##
## Events, in order: damage_dealt (with the full trace), unit_health_changed, then unit_died if the stack
## is wiped out. Damage to a target that isn't a living unit of this battle (a corpse) does nothing and
## returns no events, so a stack dies exactly once (§6). The source may be dead (death-burst triggers).

var _hooks: DamageHookSource


func _init(hooks: DamageHookSource = null) -> void:
	_hooks = hooks if hooks != null else DamageHookSource.new()


func deal(state: BattleState, request: DamageRequest) -> Array[BattleEvent]:
	var target := request.target
	if target == null or state.unit(target.id) != target:
		return []
	var critical := roll_critical(state, DamageCalculator.crit_chance(request))
	var breakdown := DamageCalculator.compute(request, critical, _hooks.hooks_for(state), state)
	var killed := target.health.take_damage(breakdown.amount, target.stats.value(StatIds.HP))

	var source_id := request.source.id if request.source else DamageDealtEvent.NO_SOURCE
	var events: Array[BattleEvent] = [
		DamageDealtEvent.new(source_id, target.id, breakdown.amount, critical, killed, request.tags, breakdown.trace),
		UnitHealthChangedEvent.of(target),
	]
	if target.is_dead():
		state.kill_unit(target)
		events.append(UnitDiedEvent.new(target.id, source_id))
	return events


## The exact preview of `request` in this battle (hooks included), for the client and the AI.
func preview(state: BattleState, request: DamageRequest) -> DamagePreview:
	return DamageCalculator.preview(request, _hooks.hooks_for(state), state)


## One crit roll for a whole stack (§4.2). The generator is used only when 0 < chance < 100.
static func roll_critical(state: BattleState, chance: int) -> bool:
	if chance <= 0:
		return false
	if chance >= 100:
		return true
	return state.random.roll_percent() <= chance
