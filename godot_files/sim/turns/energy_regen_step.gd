class_name EnergyRegenStep
extends TurnStartStep
## Start of turn: every resource pool of the actor with a regeneration stat refills by it, up to its maximum
## (docs/design/turn-order-and-actions.md §2, step 3). A commander's Tactics Points have no regeneration stat
## yet, so they don't refill.


func run(_state: BattleState, actor: BattleActor) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	for pool in actor.pools.all():
		if pool.regen(actor.stats) > 0:
			events.append(UnitPoolChangedEvent.new(actor.id, pool.def.id, pool.current))
	return events
