class_name IncomeStep
extends DayEndStep
## Pays every player the income of what they own (docs/strategic design/items-and-map-sites.md §4): per object
## amount x (100 + bonuses) / 100, rounded down. Bonuses come from the same owner's objects in the same territory.


func run(state: AdventureState) -> Array[AdventureEvent]:
	var bonuses := _bonuses(state)
	var income: Dictionary[int, Dictionary] = {}
	for id in state.owned_objects():
		var owner := state.owner_of(id)
		var percent: int = 100 + bonuses.get(Vector2i(owner, state.index.object(id).territory), 0)
		for effect in state.index.object_def(id).passive:
			var amounts := effect.daily_income()
			for resource in amounts:
				var sums: Dictionary[StringName, int] = income.get_or_add(owner, {} as Dictionary[StringName, int])
				sums[resource] = sums.get(resource, 0) + amounts[resource] * percent / 100
	var events: Array[AdventureEvent] = []
	for player in state.player_ids():
		if income.has(player):
			for resource: StringName in income[player]:
				state.player(player).gain(resource, income[player][resource])
			events.append(IncomePaidEvent.new(player, income[player]))
	return events


## (owner, territory) -> percent.
static func _bonuses(state: AdventureState) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for id in state.owned_objects():
		var key := Vector2i(state.owner_of(id), state.index.object(id).territory)
		for effect in state.index.object_def(id).passive:
			out[key] = out.get(key, 0) + effect.income_bonus_pct()
	return out
