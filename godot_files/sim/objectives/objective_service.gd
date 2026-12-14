class_name ObjectiveService
extends RefCounted
## The one place that changes a battle's objective state (state.objectives; docs/design/objectives-and-victory.md
## §3). Stateless: everything it changes lives in BattleState, so one instance serves any number of battles.
## Reached from the turn flow (ObjectiveStartStep, ObjectiveRoundEndStep) and from events
## (ObjectiveTriggerProvider). Every method returns the events it caused, in order.


## The only path that adds VP (§2): adds `amount` to the mission's side and fires victory_points_scored with the
## side's and its alliance's new totals. Nothing for amount <= 0.
func score(state: BattleState, mission: Mission, amount: int) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if amount <= 0:
		return events
	var objectives := state.objectives
	objectives.add_vp(mission.side, amount)
	events.append(VictoryPointsScoredEvent.new(mission.side, amount, mission.def_id, mission.id,
		objectives.side_vp(mission.side), objectives.alliance_vp(state.relations, mission.side)))
	return events


## True when some active mission's objective reacts to events of this type (the trigger provider asks this for
## every event, so it stays a short scan).
func reacts_to(state: BattleState, event_type: StringName) -> bool:
	for mission in _active_missions(state):
		var def := state.objectives.def(mission.def_id)
		if def != null and def.reacts_to().has(event_type):
			return true
	return false


## Lets every active mission whose objective reacts to this event's type score for it, in mission order
## (_active_missions). A secondary that scores is completed (§3.3): score, mission_completed, out of the hand,
## then a replacement is dealt. The missions are a snapshot taken before any of them runs, so a replacement
## dealt here doesn't react to the event that freed its slot. A side no longer in the battle scores nothing (§2).
func on_event(state: BattleState, event: BattleEvent) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var ctx := ObjectiveContext.of(state)
	var event_type := event.event_type()
	for mission in _active_missions(state):
		if not state.side_in_battle(mission.side):
			continue
		var def := state.objectives.def(mission.def_id)
		if def == null or not def.reacts_to().has(event_type):
			continue
		var amount := def.on_event(ctx, mission, event)
		events.append_array(score(state, mission, amount))
		if amount > 0 and def.category == ObjectiveDef.Category.SECONDARY:
			events.append_array(_complete(state, mission))
	return events


## End-of-round scoring (§3.2): every primary of a side still in the battle scores its on_round_end VP, by
## ascending side. Secondaries don't score here (their round-end upkeep is refresh_hands).
func on_round_end(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var ctx := ObjectiveContext.of(state)
	for mission in state.objectives.sorted_primaries():
		if not state.side_in_battle(mission.side):
			continue
		var def := state.objectives.def(mission.def_id)
		if def != null:
			events.append_array(score(state, mission, def.on_round_end(ctx, mission)))
	return events


## Fills the side's hand up to hand_size (§3.3). Per mission dealt: the candidates in fixed order (pool order,
## then each objective's params in its own sorted order), minus any identical (same objective and params) to a
## mission already in the hand; one roll of state.random picks one, which joins the hand (mission_dealt). With
## no candidate the hand stays short and nothing is rolled, so a scenario without a pool rolls nothing.
func deal(state: BattleState, side: int) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var objectives := state.objectives
	if not objectives.has_vp_play():
		return events
	var ctx := ObjectiveContext.of(state)
	while objectives.hand(side).size() < objectives.hand_size():
		var candidates := _candidates(state, ctx, side)
		if candidates.is_empty():
			break
		var picked: Array = candidates[state.random.roll(0, candidates.size() - 1)]
		var mission := Mission.new()
		mission.id = objectives.next_mission_id()
		mission.def_id = (picked[0] as ObjectiveDef).id
		mission.side = side
		mission.params = picked[1]
		objectives.add_to_hand(mission)
		events.append(MissionDealtEvent.new(side, mission.to_dict()))
	return events


## Deals every side its hand, by ascending side (battle start, §3.3).
func deal_all(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if not state.objectives.has_vp_play():
		return events
	for side in state.relations.side_ids():
		events.append_array(deal(state, side))
	return events


## Round end (§3.3), after the primaries: first every hand drops its missions that can no longer be completed
## (mission_discarded), by ascending side then mission id; then every hand is refilled, by ascending side.
func refresh_hands(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var objectives := state.objectives
	if not objectives.has_vp_play():
		return events
	var ctx := ObjectiveContext.of(state)
	for side in state.relations.side_ids():
		for mission in objectives.hand(side):
			var def := objectives.def(mission.def_id)
			if def != null and not def.is_possible(ctx, mission):
				objectives.remove_from_hand(side, mission.id)
				events.append(MissionDiscardedEvent.new(side, mission.id))
	events.append_array(deal_all(state))
	return events


## A secondary that scored leaves the hand and is replaced at once.
func _complete(state: BattleState, mission: Mission) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = [MissionCompletedEvent.new(mission.side, mission.id)]
	state.objectives.remove_from_hand(mission.side, mission.id)
	events.append_array(deal(state, mission.side))
	return events


## [ObjectiveDef, params] pairs the side may be dealt now, in their fixed order.
func _candidates(state: BattleState, ctx: ObjectiveContext, side: int) -> Array:
	var out := []
	var hand := state.objectives.hand(side)
	for def in state.objectives.setup.secondary_pool:
		for params in def.candidates(ctx, side):
			if not _held(hand, def.id, params):
				out.append([def, params])
	return out


static func _held(hand: Array[Mission], def_id: StringName, params: Dictionary) -> bool:
	for m in hand:
		if m.def_id == def_id and m.params == params:
			return true
	return false


## The missions that react to events, in their fixed order: primaries by ascending side, then the hands by
## ascending side and mission id. A snapshot, so scoring may change the hands.
func _active_missions(state: BattleState) -> Array[Mission]:
	var out := state.objectives.sorted_primaries()
	for side in state.relations.side_ids():
		out.append_array(state.objectives.hand(side))
	return out


## Captures every site under the unit's footprint that its side doesn't own yet (§3.1), in site-id order.
## Fires site_captured per site whose owner changes; nothing in a battle without objective play.
func capture_under(state: BattleState, unit: BattleUnit) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var objectives := state.objectives
	if not objectives.has_vp_play():
		return events
	for site in objectives.sorted_sites():
		if site.owner_side == unit.side or not Footprint.contains(unit.anchor, unit.size(), site.cell):
			continue
		var previous := site.owner_side
		objectives.set_owner(site.id, unit.side)
		events.append(SiteCapturedEvent.new(site.id, unit.side, previous, unit.id))
	return events
