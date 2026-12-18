class_name OrderRunner
extends RefCounted
## Submits a batch of orders through BattleEngine for the battle controllers: in sequence, stopping at the first
## rejection. An order interrupted on the way (order_interrupted, e.g. the attacker died on its path) is reported
## like a rejection. `orders` is an untyped Array of BattleOrder (typed arrays of sim classes built in Node scripts
## leak in Godot 4.7).


## What a batch did: every event of the accepted orders, and the message to show ("" if none).
class Outcome:
	extends RefCounted
	var events: Array[BattleEvent] = []
	var rejection := ""


static func submit_all(engine: BattleEngine, state: BattleState, orders: Array) -> Outcome:
	var outcome := Outcome.new()
	for order: BattleOrder in orders:
		var result := engine.submit(state, order)
		if not result.is_ok():
			outcome.rejection = result.message
			break
		outcome.events.append_array(result.events)
		for e in result.events:
			var interrupted := e as OrderInterruptedEvent
			if interrupted != null:
				outcome.rejection = "%s interrupted: %s" % [String(interrupted.stage_type).capitalize(),
					interrupted.reason]
	return outcome
