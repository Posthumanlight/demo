class_name AdventureEngine
extends RefCounted
## The turn flow of a match on the adventure map and the only way to give it orders
## (docs/strategic design/map-turns-and-orders.md §1-§3). Stateless: everything is in the AdventureMatch.
##
## Players act on own copies of the truth. The day is played by groups of players, one after the other: one group of everybody
## while turns are simultaneous, groups of one otherwise. When a group is done its turns are compared and applied; players who
## clashed go back in front as groups of one. A group of one can't clash, so both modes are the same code.

const Code := OrderResult.Code
const Mode := AdventureMatch.Mode

var _handlers: Dictionary[StringName, AdventureOrderHandler] = {}
var _day_end: Array[DayEndStep] = []


## The rules of an order that changes the map.
func register(order_type: StringName, handler: AdventureOrderHandler) -> AdventureEngine:
	_handlers[order_type] = handler
	return self


## Runs after the last turn of a day, in the order added.
func add_day_end_step(step: DayEndStep) -> AdventureEngine:
	_day_end.append(step)
	return self


## Opens the first day. Call once.
func start(adventure: AdventureMatch) -> void:
	_group_players(adventure)
	_open_turns(adventure)


## Who may play now: the players of the open group who haven't ended the turn.
func open_players(adventure: AdventureMatch) -> PackedInt32Array:
	var out := PackedInt32Array()
	for player: int in adventure.turns:
		if not adventure.turns[player].ended:
			out.append(player)
	out.sort()
	return out


## The map as this player may know it: its own copy during the open group's turns, else the truth. Read only.
func view_of(adventure: AdventureMatch, player: int) -> AdventureState:
	return adventure.turns[player].state if adventure.turns.has(player) else adventure.state


## What happened since the player last asked, without its own doing: Array of AdventureEvent.
func take_news(adventure: AdventureMatch, player: int) -> Array:
	return adventure.take_news(player)


func validate(adventure: AdventureMatch, order: AdventureOrder) -> AdventureOrderResult:
	if order is VoteOrder:
		if adventure.mode == Mode.SIMULTANEOUS:
			return AdventureOrderResult.fail(Code.UNSUPPORTED_ORDER, "turns are simultaneous already")
		if adventure.state.player(order.player) == null:
			return AdventureOrderResult.fail(Code.NOT_YOUR_TURN, "no player %d" % order.player)
		return AdventureOrderResult.ok()
	if not open_players(adventure).has(order.player):
		return AdventureOrderResult.fail(Code.NOT_YOUR_TURN, "player %d can't play now" % order.player)
	if order is EndDayOrder:
		return AdventureOrderResult.ok()
	if not _handlers.has(order.order_type()):
		return AdventureOrderResult.fail(Code.UNSUPPORTED_ORDER, "no handler for '%s'" % order.order_type())
	return _handlers[order.order_type()].validate(adventure.turns[order.player].state, order)


## Checks an order and carries it out at once. The events are what the player itself sees of it; what the turn's end brings
## comes as news.
func submit(adventure: AdventureMatch, order: AdventureOrder) -> AdventureOrderResult:
	var check := validate(adventure, order)
	if not check.is_ok():
		return check
	adventure.log.append(order)
	if order is VoteOrder:
		return AdventureOrderResult.ok(_vote(adventure, order as VoteOrder))
	var turn := adventure.turns[order.player]
	if order is EndDayOrder:
		turn.ended = true
		if open_players(adventure).is_empty():
			_close_group(adventure)
		return AdventureOrderResult.ok()
	var events := _handlers[order.order_type()].apply(turn.state, order)
	turn.orders.append(order)
	turn.events.append_array(events)
	return AdventureOrderResult.ok(events)


func _vote(adventure: AdventureMatch, order: VoteOrder) -> Array[AdventureEvent]:
	adventure.set_vote(order.player, order.wants)
	var event := VoteCastEvent.new(order.player, order.wants)
	_tell_others(adventure, order.player, event)
	return [event]


## Brings the finished turns of the open group together and lets the next players play.
func _close_group(adventure: AdventureMatch) -> void:
	var group: PackedInt32Array = adventure.groups.pop_front()
	var turns: Array[PlayerTurn] = []
	for player in group:
		turns.append(adventure.turns[player])
	adventure.turns.clear()
	var clashes := ClashFinder.find(turns, adventure.state, _repeat)
	if not clashes.is_empty():
		_rewind(adventure, group, clashes)
	for turn in turns:
		if not clashes.any(func(clash: TurnClash) -> bool: return clash.involves(turn.player)):
			_apply(adventure, turn)
	if adventure.groups.is_empty():
		_end_day(adventure)
	_open_turns(adventure)


## The clashed players' turns are forgotten; they play the day again, one after another.
func _rewind(adventure: AdventureMatch, group: PackedInt32Array, clashes: Array[TurnClash]) -> void:
	for clash in clashes:
		for player: int in [clash.a, clash.b]:
			adventure.tell(player, TurnsClashedEvent.new(clash))
	_change_mode(adventure, Mode.SEQUENTIAL)
	var again: Array[PackedInt32Array] = []
	for player in group:
		if clashes.any(func(clash: TurnClash) -> bool: return clash.involves(player)):
			again.append(PackedInt32Array([player]))
	again.append_array(adventure.groups)
	adventure.groups = again


## Brings a turn into the truth, all of it or nothing. It clashed with nobody, so it comes out as the player saw it.
func _apply(adventure: AdventureMatch, turn: PlayerTurn) -> void:
	var next := adventure.state.copy()
	if not _repeat(turn, next):
		push_error("player %d's turn clashed with nobody but can't be repeated" % turn.player)
		return
	adventure.state = next
	for event in turn.events:
		_tell_others(adventure, turn.player, event)


## Plays a turn's orders on `state`; false if one is refused there or anything comes out differently than on the player's copy.
func _repeat(turn: PlayerTurn, state: AdventureState) -> bool:
	var events: Array[AdventureEvent] = []
	for order in turn.orders:
		var handler := _handlers[order.order_type()]
		if not handler.validate(state, order).is_ok():
			return false
		events.append_array(handler.apply(state, order))
	return _dicts(events) == _dicts(turn.events)


static func _dicts(events: Array[AdventureEvent]) -> Array:
	return events.map(func(event: AdventureEvent) -> Dictionary: return event.to_dict())


func _end_day(adventure: AdventureMatch) -> void:
	for step in _day_end:
		for event in step.run(adventure.state):
			_tell_all(adventure, event)
	if adventure.voters() == adventure.state.player_ids():
		_change_mode(adventure, Mode.SIMULTANEOUS)
	adventure.state.day += 1
	_tell_all(adventure, DayStartedEvent.new(adventure.state.day))
	_group_players(adventure)


func _change_mode(adventure: AdventureMatch, mode: AdventureMatch.Mode) -> void:
	adventure.clear_votes()
	if adventure.mode != mode:
		adventure.mode = mode
		_tell_all(adventure, TurnModeChangedEvent.new(mode))


## Everybody has to play the new day: together, or one after another.
static func _group_players(adventure: AdventureMatch) -> void:
	var players := adventure.state.player_ids()
	adventure.groups.clear()
	if adventure.mode == Mode.SIMULTANEOUS:
		adventure.groups.append(players)
		return
	for player in players:
		adventure.groups.append(PackedInt32Array([player]))


static func _open_turns(adventure: AdventureMatch) -> void:
	for player in adventure.groups[0]:
		adventure.turns[player] = PlayerTurn.create(player, adventure.state.copy())


static func _tell_all(adventure: AdventureMatch, event: AdventureEvent) -> void:
	for player in adventure.state.player_ids():
		adventure.tell(player, event)


static func _tell_others(adventure: AdventureMatch, doer: int, event: AdventureEvent) -> void:
	for player in adventure.state.player_ids():
		if player != doer:
			adventure.tell(player, event)
