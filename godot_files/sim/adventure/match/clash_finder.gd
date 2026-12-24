class_name ClashFinder
extends RefCounted
## Finds the players whose finished turns of the same day exclude each other
## (docs/strategic design/map-turns-and-orders.md §2.3). Every pair is checked, so who finished first plays no part.


## What a turn left behind.
class Trail:
	extends RefCounted
	var player := 0
	## Objects and guards only one player can use a day.
	var used: Dictionary[int, bool] = {}
	## Territories a hero of the player came into, and all it was in at any time of the day.
	var entered: Dictionary[int, bool] = {}
	var present: Dictionary[int, bool] = {}


## At most one clash per pair, by player order; the reason that says most to the players goes first. `morning`: the state all
## these turns started from. `repeat`: Callable(turn: PlayerTurn, state: AdventureState) -> bool, plays a turn on a state and
## tells whether everything came out as the player saw it.
static func find(turns: Array[PlayerTurn], morning: AdventureState, repeat: Callable) -> Array[TurnClash]:
	var sorted := turns.duplicate()
	sorted.sort_custom(func(x: PlayerTurn, y: PlayerTurn) -> bool: return x.player < y.player)
	var trails: Array[Trail] = []
	for turn in sorted:
		trails.append(_trail(turn))
	var out: Array[TurnClash] = []
	for i in trails.size():
		for j in range(i + 1, trails.size()):
			var clash := _between(trails[i], trails[j])
			if clash == null and _order_matters(sorted[i], sorted[j], morning, repeat):
				clash = TurnClash.create(trails[i].player, trails[j].player, TurnClash.Kind.ORDER, 0)
			if clash != null:
				out.append(clash)
	return out


## Whether two turns are not independent: played one after the other, in either order, both must come out as their players saw
## them and lead to the same state. Two heroes who share a territory can block each other's tiles; later orders will find other
## ways.
static func _order_matters(one: PlayerTurn, two: PlayerTurn, morning: AdventureState, repeat: Callable) -> bool:
	var results: Array[Dictionary] = []
	for order: Array in [[one, two], [two, one]]:
		var state := morning.copy()
		for turn: PlayerTurn in order:
			if not repeat.call(turn, state):
				return true
		results.append(state.to_dict())
	return results[0] != results[1]


static func _between(one: Trail, two: Trail) -> TurnClash:
	var used := _shared(one.used, two.used)
	if not used.is_empty():
		return TurnClash.create(one.player, two.player, TurnClash.Kind.USED, used[0])
	var met := _shared(one.entered, two.present)
	met.append_array(_shared(two.entered, one.present))
	met.sort()
	if not met.is_empty():
		return TurnClash.create(one.player, two.player, TurnClash.Kind.TERRITORY, met[0])
	return null


static func _trail(turn: PlayerTurn) -> Trail:
	var out := Trail.new()
	out.player = turn.player
	var map := turn.state.map
	for event in turn.events:
		if event.used_id() != 0:
			out.used[event.used_id()] = true
		var moved := event as HeroMovedEvent
		if moved != null:
			var at := map.territory_at(moved.from)
			out.present[at] = true
			for cell in moved.path:
				if map.territory_at(cell) != at:
					at = map.territory_at(cell)
					out.entered[at] = true
					out.present[at] = true
		var met := event as HeroesMetEvent
		if met != null:
			# It may have been stopped just outside, when an own hero stands on the first tile.
			out.entered[met.territory] = true
	for hero in turn.state.heroes_of(turn.player):
		out.present[map.territory_at(hero.cell)] = true
	return out


## Keys of both, sorted.
static func _shared(one: Dictionary[int, bool], two: Dictionary[int, bool]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for key in one:
		if two.has(key):
			out.append(key)
	out.sort()
	return out
