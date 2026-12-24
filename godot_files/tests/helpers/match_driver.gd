class_name MatchDriver
extends RefCounted
## Plays a match on MatchFixtures.three_homes through the engine (test-only).

var engine: AdventureEngine
var adventure: AdventureMatch
## Messages of orders that were refused.
var refused := PackedStringArray()


func _init(state: AdventureState) -> void:
	engine = AdventureServices.create_default().engine
	adventure = AdventureMatch.new(state)
	engine.start(adventure)


func submit(order: AdventureOrder) -> AdventureOrderResult:
	var result := engine.submit(adventure, order)
	if not result.is_ok():
		refused.append(result.message)
	return result


## Walks a hero from where its player sees it through these corners.
func walk(player: int, hero_id: int, corners: Array[Vector2i]) -> AdventureOrderResult:
	var all: Array[Vector2i] = [engine.view_of(adventure, player).hero(hero_id).cell]
	all.append_array(corners)
	return submit(MoveHeroOrder.new(player, hero_id, MatchFixtures.path(all)))


func end(player: int) -> AdventureOrderResult:
	return submit(EndDayOrder.new(player))


func end_all(players: Array) -> void:
	for player: int in players:
		end(player)


func vote(player: int, wants := true) -> AdventureOrderResult:
	return submit(VoteOrder.new(player, wants))


func view(player: int) -> AdventureState:
	return engine.view_of(adventure, player)


func news(player: int) -> Array:
	return engine.take_news(adventure, player)


func news_types(player: int) -> Array:
	return news(player).map(func(event: AdventureEvent) -> StringName: return event.event_type())


func open() -> PackedInt32Array:
	return engine.open_players(adventure)


## Players 1 and 2 claim the same mine, player 3 takes its pile; nobody has ended the turn.
func race_for_the_mine() -> void:
	walk(1, 1, [Vector2i(7, 4), Vector2i(10, 7), Vector2i(11, 7)])
	walk(2, 2, [Vector2i(11, 7)])
	walk(3, 3, [Vector2i(30, 4)])
