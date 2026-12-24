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


## At most one clash per pair, by player order. Using the same thing says more than having met there, so it goes first.
static func find(turns: Array[PlayerTurn]) -> Array[TurnClash]:
	var trails: Array[Trail] = []
	for turn in turns:
		trails.append(_trail(turn))
	trails.sort_custom(func(x: Trail, y: Trail) -> bool: return x.player < y.player)
	var out: Array[TurnClash] = []
	for i in trails.size():
		for j in range(i + 1, trails.size()):
			var clash := _between(trails[i], trails[j])
			if clash != null:
				out.append(clash)
	return out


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
