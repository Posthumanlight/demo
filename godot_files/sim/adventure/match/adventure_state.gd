class_name AdventureState
extends RefCounted
## What is true on the adventure map at one moment of a match: the day, the players' stocks, the heroes, who owns what, what
## was taken and beaten (docs/strategic design/map-turns-and-orders.md §9). The map itself never changes and is shared by all
## copies. Whose turn it is is AdventureMatch's business.
##
## Only order handlers, visits and day-end steps change it.

## Bump when the serialized shape changes.
const VERSION := 1

var index: AdventureMapIndex
var map: AdventureMapDef:
	get:
		return index.map
var rules: AdventureRules:
	get:
		return index.rules
var day := 1

var _players: Dictionary[int, AdventurePlayer] = {}
var _heroes: Dictionary[int, AdventureHero] = {}
## Object id -> player, only of owned objects.
var _owners: Dictionary[int, int] = {}
var _taken: Dictionary[int, bool] = {}
var _beaten: Dictionary[int, bool] = {}


func _init(p_index: AdventureMapIndex) -> void:
	index = p_index


## Null when there is no such player.
func player(id: int) -> AdventurePlayer:
	return _players.get(id)


## In player order.
func player_ids() -> PackedInt32Array:
	return _sorted(_players)


func add_player(added: AdventurePlayer) -> void:
	_players[added.id] = added


## Null when there is no such hero.
func hero(id: int) -> AdventureHero:
	return _heroes.get(id)


## By id.
func sorted_heroes() -> Array[AdventureHero]:
	var out: Array[AdventureHero] = []
	for id in _sorted(_heroes):
		out.append(_heroes[id])
	return out


func heroes_of(player_id: int) -> Array[AdventureHero]:
	return sorted_heroes().filter(func(found: AdventureHero) -> bool: return found.player == player_id)


## Null when nobody stands there.
func hero_at(cell: Vector2i) -> AdventureHero:
	for found in sorted_heroes():
		if found.cell == cell:
			return found
	return null


## Whether a hero other than `walker` stands there.
func is_occupied(cell: Vector2i, walker: AdventureHero) -> bool:
	return sorted_heroes().any(func(other: AdventureHero) -> bool: return other != walker and other.cell == cell)


## What `walker` pays for one step; TileSearch.BLOCKED if it can't enter the tile: the land, a building or another player's
## hero is in the way.
func step_cost(walker: AdventureHero, from: Vector2i, to: Vector2i) -> int:
	var there := hero_at(to)
	if there != null and there.player != walker.player:
		return TileSearch.BLOCKED
	return index.step_cost(from, to)


## A fresh hero with a whole day's movement, and the next free id.
func add_hero(player_id: int, def: HeroDef, cell: Vector2i) -> AdventureHero:
	var added := AdventureHero.new()
	added.id = 1
	while _heroes.has(added.id):
		added.id += 1
	added.player = player_id
	added.def = def
	added.cell = cell
	added.moves = added.max_moves()
	_heroes[added.id] = added
	return added


## The player who owns an object; 0 = nobody.
func owner_of(object_id: int) -> int:
	return _owners.get(object_id, 0)


func set_owner(object_id: int, player_id: int) -> void:
	_owners[object_id] = player_id


## Ids of every object that belongs to somebody, sorted.
func owned_objects() -> PackedInt32Array:
	return _sorted(_owners)


## Whether a pickup is gone.
func is_taken(object_id: int) -> bool:
	return _taken.has(object_id)


func take(object_id: int) -> void:
	_taken[object_id] = true


func is_beaten(guard_id: int) -> bool:
	return _beaten.has(guard_id)


func beat(guard_id: int) -> void:
	_beaten[guard_id] = true


## The guards still standing, in map order.
func living_guards() -> Array[AdventureGuard]:
	return map.guards.filter(func(guard: AdventureGuard) -> bool: return not is_beaten(guard.id))


## An independent state on the same map. Goes through the serialized form, so a field that is forgotten there shows at once.
func copy() -> AdventureState:
	return from_dict(to_dict(), index).value


func to_dict() -> Dictionary:
	return {
		"v": VERSION, "day": day,
		"players": Array(player_ids()).map(func(id: int) -> Dictionary: return _players[id].to_dict()),
		"heroes": sorted_heroes().map(func(found: AdventureHero) -> Dictionary: return found.to_dict()),
		"owners": Array(owned_objects()).map(func(id: int) -> Dictionary: return {"object": id, "player": _owners[id]}),
		"taken": Array(_sorted(_taken)), "beaten": Array(_sorted(_beaten)),
	}


## SimResult with the state, or every problem found in the data. `p_index`: of the map the state belongs to.
static func from_dict(data: Dictionary, p_index: AdventureMapIndex) -> SimResult:
	var reader := JsonReader.of(data)
	var version := reader.int_field("v", 0, 1 << 30)
	if reader.errors().is_empty() and version != VERSION:
		return SimResult.fail(PackedStringArray([
			"match state version %d is not supported (expected %d)" % [version, VERSION]]))
	var out := new(p_index)
	out.day = reader.int_field("day", 1, 1 << 30)
	for part in reader.objects("players"):
		out.add_player(AdventurePlayer.read(part, p_index.rules))
	for part in reader.objects("heroes"):
		var found := AdventureHero.read(part, p_index.map, p_index.rules)
		_check_player(out, part, found.player)
		out._heroes[found.id] = found
	for part in reader.objects("owners"):
		var id := part.int_field("object", 1, AdventureObject.MAX_ID)
		if p_index.object(id) == null:
			part.fail("object", "no object %d" % id)
		var owner := part.int_field("player", 1, AdventureRegion.MAX_PLAYERS)
		_check_player(out, part, owner)
		out._owners[id] = owner
		part.finish()
	for id in reader.ints_field("taken", 1, AdventureObject.MAX_ID):
		if p_index.object(id) == null:
			reader.fail("taken", "no object %d" % id)
		out._taken[id] = true
	for id in reader.ints_field("beaten", 1, AdventureObject.MAX_ID):
		if p_index.guard(id) == null:
			reader.fail("beaten", "no guard %d" % id)
		out._beaten[id] = true
	reader.finish()
	return SimResult.ok(out) if reader.errors().is_empty() else SimResult.fail(reader.errors())


static func _check_player(state: AdventureState, reader: JsonReader, player_id: int) -> void:
	if state.player(player_id) == null:
		reader.fail("player", "no player %d" % player_id)


static func _sorted(ids: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array(ids.keys())
	out.sort()
	return out
