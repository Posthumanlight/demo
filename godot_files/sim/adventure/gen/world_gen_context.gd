class_name WorldGenContext
extends RefCounted
## The map under construction during one generation attempt. Steps (WorldGenStep) read and change it in order; a step that
## can't do its job calls `fail`, and the attempt ends. Layers have one entry per tile, row-major.

const NONE := AdventureMapDef.NO_TERRITORY

var template: WorldTemplate
var rules: AdventureRules
var tuning: WorldGenTuning
var random: MapGenRandom
var size := Vector2i.ZERO
## Region index; NONE on the map's edge. Impassable land keeps its region (it is painted with the region's theme).
var region_of := PackedByteArray()
## Territory index; NONE = impassable, or not given out yet.
var territory_of := PackedByteArray()
## 1 on road tiles.
var road := PackedByteArray()
## 1 on tiles that must stay walkable so that every link can be used, but aren't roads.
var trail := PackedByteArray()
## 1 where nothing more may be placed: under objects and guards, and in crossings.
var occupied := PackedByteArray()
## Terrain layer: indices into `terrain_ids`.
var terrain := PackedByteArray()
var terrain_ids: Array[StringName] = []
var region_plans: Array[RegionPlan] = []
var territory_plans: Array[TerritoryPlan] = []
## Open links by territory pair, then the crossings in the order of the template's connections.
var links: Array[TerritoryLink] = []
var objects: Array[AdventureObject] = []
var guards: Array[AdventureGuard] = []
## Why the attempt failed; empty = fine so far.
var failure := ""

var _noise_fields: Dictionary[Vector2i, PackedInt32Array] = {}


func _init(request: WorldGenRequest, p_rules: AdventureRules, attempt: int) -> void:
	template = request.template
	rules = p_rules
	tuning = p_rules.tuning
	random = MapGenRandom.new(request.seed, attempt)


func fail(reason: String) -> void:
	failure = reason


## Sets the map's size and clears every layer.
func set_size(p_size: Vector2i) -> void:
	size = p_size
	region_of = layer(NONE)
	territory_of = layer(NONE)
	road = layer(0)
	trail = layer(0)
	occupied = layer(0)


func index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func cell_at(tile: int) -> Vector2i:
	return Vector2i(tile % size.x, tile / size.x)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## Walkable land.
func is_open(cell: Vector2i) -> bool:
	return in_bounds(cell) and territory_of[index(cell)] != NONE


func region_spec(region: int) -> RegionSpec:
	return region_plans[region].spec


## Keeps a seat usable after land became impassable: it moves to the nearest open tile of its territory, if any.
func move_seat_to_open_land(territory: int) -> void:
	var plan := territory_plans[territory]
	if territory_of[index(plan.seat)] == territory:
		return
	var old := plan.seat
	var best_distance := -1
	for tile in territory_of.size():
		if territory_of[tile] != territory:
			continue
		var distance := (cell_at(tile) - old).length_squared()
		if best_distance < 0 or distance < best_distance:
			best_distance = distance
			plan.seat = cell_at(tile)


func place_object(def: MapObjectDef, territory: int, anchor: Vector2i) -> AdventureObject:
	var item := AdventureObject.new()
	item.id = _next_id()
	item.def_id = def.id
	item.anchor = anchor
	item.territory = territory
	objects.append(item)
	for cell in def.footprint(anchor):
		occupied[index(cell)] = 1
	return item


## `object_id` 0 = the guard of a crossing.
func place_guard(cell: Vector2i, strength: int, object_id: int) -> AdventureGuard:
	var guard := AdventureGuard.new()
	guard.id = _next_id()
	guard.cell = cell
	guard.strength = strength
	guard.object_id = object_id
	guards.append(guard)
	occupied[index(cell)] = 1
	return guard


func entrance_of(item: AdventureObject) -> Vector2i:
	return rules.object_def(item.def_id).entrance_cell(item.anchor)


## The tiles of each territory, row-major.
func tiles_by_territory() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for i in territory_plans.size():
		out.append(PackedInt32Array())
	for tile in territory_of.size():
		if territory_of[tile] != NONE:
			out[territory_of[tile]].append(tile)
	return out


## The layer's tiles with a 1, and every tile next to one of them.
func widened(mask: PackedByteArray) -> PackedByteArray:
	var out := mask.duplicate()
	for tile in mask.size():
		if mask[tile] == 1:
			for y in range(maxi(tile / size.x - 1, 0), mini(tile / size.x + 2, size.y)):
				for x in range(maxi(tile % size.x - 1, 0), mini(tile % size.x + 2, size.x)):
					out[y * size.x + x] = 1
	return out


## 1 on open tiles with another territory next to them; `with_walls` also on those next to impassable land.
func border_tiles(with_walls: bool) -> PackedByteArray:
	var out := layer(0)
	for y in size.y:
		for x in size.x:
			var tile := y * size.x + x
			var own := territory_of[tile]
			# The other four directions were compared from the tiles before this one.
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
				if x + step.x < 0 or x + step.x >= size.x or y + step.y >= size.y:
					continue
				var next := tile + step.y * size.x + step.x
				var other := territory_of[next]
				if own == other or (not with_walls and (own == NONE or other == NONE)):
					continue
				out[tile] = 1 if own != NONE else 0
				out[next] = 1 if other != NONE else 0
	return out


## The tiles sorted by noise, highest first (ties: highest tile first).
static func by_noise(tiles: PackedInt32Array, values: PackedInt32Array) -> PackedInt32Array:
	var keys := PackedInt32Array()
	for tile in tiles:
		keys.append((values[tile] << 16) | tile)
	keys.sort()
	keys.reverse()
	for i in keys.size():
		keys[i] &= 0xFFFF
	return keys


func _next_id() -> int:
	return objects.size() + guards.size() + 1


## Smooth noise 0..1023 for the whole map. Each use has its own `salt`, so that uses don't resemble each other.
func noise(salt: int, lattice: int) -> PackedInt32Array:
	var key := Vector2i(salt, lattice)
	if not _noise_fields.has(key):
		_noise_fields[key] = IntNoise.field(MapGenRandom.mix64(random.base_seed + salt), size, lattice, 2)
	return _noise_fields[key]


## A layer of the map's size filled with one value.
func layer(value: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	out.fill(value)
	return out
