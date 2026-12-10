class_name DamageService
extends RefCounted
## The only code that removes HP from units (docs/design/attacks-and-damage.md §4, §6).
## Rolls the crit with the battle's generator, runs DamageCalculator, applies the result to the
## target's stack and handles death. Stateless; lives in BattleServices.
##
## Events, in order: damage_dealt, unit_health_changed, then unit_died if the stack is wiped out.


func deal(state: BattleState, request: DamageRequest) -> Array[BattleEvent]:
	var target := request.target
	var critical := roll_critical(state, DamageCalculator.crit_chance(request))
	var breakdown := DamageCalculator.compute(request, critical)
	var killed := target.health.take_damage(breakdown.amount, target.stats.value(StatIds.HP))

	var source_id := request.source.id if request.source else DamageDealtEvent.NO_SOURCE
	var events: Array[BattleEvent] = [
		DamageDealtEvent.new(source_id, target.id, breakdown.amount, critical, killed, request.tags),
		UnitHealthChangedEvent.of(target),
	]
	if target.is_dead():
		state.kill_unit(target)
		events.append(UnitDiedEvent.new(target.id, source_id))
	return events


## One crit roll for a whole stack (§4.2). The generator is used only when 0 < chance < 100.
static func roll_critical(state: BattleState, chance: int) -> bool:
	if chance <= 0:
		return false
	if chance >= 100:
		return true
	return state.random.roll_percent() <= chance
