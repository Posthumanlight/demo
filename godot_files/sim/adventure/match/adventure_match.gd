class_name AdventureMatch
extends RefCounted
## A match on the adventure map: what is true, whose turn it is, and what players still have to learn
## (docs/strategic design/map-turns-and-orders.md). Plain data; AdventureEngine is the only code that changes it.

enum Mode { SIMULTANEOUS, SEQUENTIAL }

## Bump when the serialized shape changes.
const VERSION := 1

## The truth: every turn that was brought together is in it, no other.
var state: AdventureState
var mode: Mode = Mode.SIMULTANEOUS
## Who still has to play this day, in order. The players of the first group play now, at the same time.
var groups: Array[PackedInt32Array] = []
## Player -> turn, of the first group.
var turns: Dictionary[int, PlayerTurn] = {}
## Every accepted order since the start, End day and votes included: with the first morning, the whole match.
var log: Array[AdventureOrder] = []

var _votes: Dictionary[int, bool] = {}
## Player -> events (Array of AdventureEvent) it hasn't been told yet.
var _news: Dictionary[int, Array] = {}


func _init(p_state: AdventureState) -> void:
	state = p_state


## Who wants simultaneous turns back, in player order.
func voters() -> PackedInt32Array:
	var out := PackedInt32Array(_votes.keys())
	out.sort()
	return out


func set_vote(player: int, wants: bool) -> void:
	if wants:
		_votes[player] = true
	else:
		_votes.erase(player)


func clear_votes() -> void:
	_votes.clear()


## Something `player` learns at the start of its next turn, unless the event is meant for somebody else.
func tell(player: int, event: AdventureEvent) -> void:
	if event.audience() == AdventureEvent.EVERYBODY or event.audience() == player:
		_news.get_or_add(player, []).append(event)


## Array of AdventureEvent; gone afterwards.
func take_news(player: int) -> Array:
	var out: Array = _news.get(player, [])
	_news.erase(player)
	return out


func to_dict() -> Dictionary:
	var news := _news.keys()
	news.sort()
	var playing := turns.keys()
	playing.sort()
	return {
		"v": VERSION, "map": AdventureMapCodec.content_hash(state.map), "mode": mode, "state": state.to_dict(),
		"groups": groups.map(func(group: PackedInt32Array) -> Dictionary: return {"players": Array(group)}),
		"turns": playing.map(func(player: int) -> Dictionary: return _turn_dict(turns[player])),
		"votes": Array(voters()),
		"news": news.map(func(player: int) -> Dictionary: return {"player": player, "events": _dicts(_news[player])}),
		"log": _dicts(log),
	}


## SimResult with the match, or what is wrong with the data. `map` must be the one the match was started on.
static func from_dict(data: Dictionary, map: AdventureMapDef, rules: AdventureRules) -> SimResult:
	var reader := JsonReader.of(data)
	var version := reader.int_field("v", 0, 1 << 30)
	if reader.errors().is_empty() and version != VERSION:
		return SimResult.fail(PackedStringArray(["match version %d is not supported (expected %d)" % [version, VERSION]]))
	if reader.string_field("map") != AdventureMapCodec.content_hash(map):
		return SimResult.fail(PackedStringArray(["the match belongs to another map"]))
	var index := AdventureMapIndex.of(map, rules)
	var orders := AdventureOrderCodec.create_default()
	var events := AdventureEventCodec.create_default()
	var out := new(_read_state(reader, "state", index))
	out.mode = reader.int_field("mode", 0, Mode.size() - 1) as Mode
	for part in reader.objects("groups"):
		out.groups.append(part.ints_field("players", 1, AdventureRegion.MAX_PLAYERS))
		part.finish()
	for part in reader.objects("turns"):
		var turn := PlayerTurn.create(part.int_field("player", 1, AdventureRegion.MAX_PLAYERS),
				_read_state(part, "state", index))
		turn.orders.assign(part.decoded_field("orders", orders))
		turn.events.assign(part.decoded_field("events", events))
		turn.ended = part.int_field("ended", 0, 1) == 1
		out.turns[turn.player] = turn
		part.finish()
	for player in reader.ints_field("votes", 1, AdventureRegion.MAX_PLAYERS):
		out.set_vote(player, true)
	for part in reader.objects("news"):
		out._news[part.int_field("player", 1, AdventureRegion.MAX_PLAYERS)] = part.decoded_field("events", events)
		part.finish()
	out.log.assign(reader.decoded_field("log", orders))
	reader.finish()
	return SimResult.ok(out) if reader.errors().is_empty() else SimResult.fail(reader.errors())


static func _turn_dict(turn: PlayerTurn) -> Dictionary:
	return {"player": turn.player, "state": turn.state.to_dict(), "orders": _dicts(turn.orders),
			"events": _dicts(turn.events), "ended": int(turn.ended)}


## Serialized orders or events.
static func _dicts(items: Array) -> Array:
	return items.map(func(item: RefCounted) -> Dictionary: return item.call(&"to_dict"))


## Null (and an error in `reader`) if it can't be read.
static func _read_state(reader: JsonReader, key: String, index: AdventureMapIndex) -> AdventureState:
	var read := AdventureState.from_dict(reader.dict_field(key), index)
	for error in read.errors:
		reader.fail(key, error)
	return read.value
