class_name EnergyRegenStep
extends TurnStartStep
## Start of turn: every resource pool with a regeneration stat refills by it, up to its maximum
## (docs/design/turn-order-and-actions.md §2, step 3).


func run(_state: BattleState, unit: BattleUnit) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	for pool in unit.pools.all():
		if pool.regen(unit.stats) > 0:
			events.append(UnitPoolChangedEvent.new(unit.id, pool.def.id, pool.current))
	return events
