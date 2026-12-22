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
var region_plans: Array[RegionPlan] = []
var territory_plans: Array[TerritoryPlan] = []
## Open links by territory pair, then the crossings in the order of the template's connections.
var links: Array[TerritoryLink] = []
## Why the attempt failed; empty = fine so far.
var failure := ""


func _init(request: WorldGenRequest, p_rules: AdventureRules, attempt: int) -> void:
	template = request.template
	rules = p_rules
	tuning = p_rules.tuning
	random = MapGenRandom.new(request.seed, attempt)


func fail(reason: String) -> void:
	failure = reason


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


## Smooth noise 0..1023 for the whole map. Each use has its own `salt`, so that uses don't resemble each other.
func noise(salt: int, lattice: int) -> PackedInt32Array:
	return IntNoise.field(MapGenRandom.mix64(random.base_seed + salt), size, lattice, 2)


## A layer of the map's size filled with one value.
func layer(value: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size.x * size.y)
	out.fill(value)
	return out
