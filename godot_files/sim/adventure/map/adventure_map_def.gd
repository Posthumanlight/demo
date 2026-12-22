class_name AdventureMapDef
extends RefCounted
## A whole adventure map as it is before the first turn: tiles, regions, territories, links, objects and guards
## (adventure-map.md §8). Written once, by the generator or an editor, and never changed by a match: owners, taken
## pickups and beaten guards are match state. Content is named by id, never by its place in a catalog.
##
## `from_dict` only accepts data that is safe to index; whether the map follows the rules is AdventureMapValidator's job.

const VERSION := 1
const MAX_SIZE := 192
## Value of the territory layer on tiles that belong to nobody (impassable land).
const NO_TERRITORY := 255
const MAX_TERRITORIES := 254

var name: String
var size := Vector2i.ZERO
## Terrain palette: the terrain layer holds indices into it.
var terrain_ids: Array[StringName] = []
## One byte per tile, row-major.
var terrain := PackedByteArray()
var territory := PackedByteArray()
var regions: Array[AdventureRegion] = []
var territories: Array[AdventureTerritory] = []
var links: Array[TerritoryLink] = []
var objects: Array[AdventureObject] = []
var guards: Array[AdventureGuard] = []
## Where it came from; empty and 0 for hand-made maps.
var template_id: StringName
var seed := 0
var generator_version := 0
var attempt := 0


func index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


## Empty outside the map.
func terrain_id_at(cell: Vector2i) -> StringName:
	return terrain_ids[terrain[index(cell)]] if in_bounds(cell) else &""


## NO_TERRITORY outside the map and on impassable land.
func territory_at(cell: Vector2i) -> int:
	return territory[index(cell)] if in_bounds(cell) else NO_TERRITORY


## Lookups give null when there is nothing.
func object(id: int) -> AdventureObject:
	for item in objects:
		if item.id == id:
			return item
	return null


## The object whose footprint covers the tile.
func object_at(cell: Vector2i, rules: AdventureRules) -> AdventureObject:
	for item in objects:
		var def := rules.object_def(item.def_id)
		if def != null and Rect2i(item.anchor, def.size).has_point(cell):
			return item
	return null


func guard(id: int) -> AdventureGuard:
	for item in guards:
		if item.id == id:
			return item
	return null


func guard_at(cell: Vector2i) -> AdventureGuard:
	for item in guards:
		if item.cell == cell:
			return item
	return null


## The city or control node that owns a territory.
func node_of(territory_index: int) -> AdventureObject:
	return object(territories[territory_index].node_id)


func to_dict() -> Dictionary:
	var item_dict := func(item: RefCounted) -> Dictionary: return item.call(&"to_dict")
	return {
		"v": VERSION, "name": name, "size": SimCodec.encode_cell(size),
		"template": String(template_id), "seed": str(seed), "generator": generator_version, "attempt": attempt,
		"terrains": terrain_ids.map(func(id: StringName) -> String: return String(id)),
		"regions": regions.map(item_dict), "territories": territories.map(item_dict), "links": links.map(item_dict),
		"objects": objects.map(item_dict), "guards": guards.map(item_dict),
		"terrain": Marshalls.raw_to_base64(terrain), "territory": Marshalls.raw_to_base64(territory),
	}


## SimResult with the map, or every problem found in the data.
static func from_dict(data: Dictionary) -> SimResult:
	var reader := JsonReader.of(data)
	var version := reader.int_field("v", 0, 1 << 30)
	if reader.errors().is_empty() and version != VERSION:
		return SimResult.fail(PackedStringArray([
			"map version %d is not supported (expected %d)" % [version, VERSION]]))
	var out := new()
	out.name = reader.string_field("name", "")
	out.size = reader.point_field("size", 1, MAX_SIZE)
	out.template_id = reader.string_field("template", "")
	out.seed = reader.int64_field("seed")
	out.generator_version = reader.int_field("generator", 0, 1 << 30)
	out.attempt = reader.int_field("attempt", 0, 1 << 30)
	for id in reader.texts_field("terrains"):
		out.terrain_ids.append(StringName(id))
	for part in reader.objects("regions"):
		out.regions.append(AdventureRegion.read(part))
	for part in reader.objects("territories"):
		out.territories.append(AdventureTerritory.read(part, out.regions.size()))
	if out.territories.size() > MAX_TERRITORIES:
		reader.fail("territories", "at most %d are allowed" % MAX_TERRITORIES)
	for part in reader.objects("links"):
		out.links.append(TerritoryLink.read(part, out.size, out.territories.size()))
	for part in reader.objects("objects"):
		out.objects.append(AdventureObject.read(part, out.size, out.territories.size()))
	for part in reader.objects("guards"):
		out.guards.append(AdventureGuard.read(part, out.size))
	out.terrain = _read_layer(reader, "terrain", out.size, out.terrain_ids.size(), -1)
	out.territory = _read_layer(reader, "territory", out.size, out.territories.size(), NO_TERRITORY)
	reader.finish()
	return SimResult.ok(out) if reader.errors().is_empty() else SimResult.fail(reader.errors())


## A tile layer: base64 of one byte per tile, each below `count` or equal to `also_allowed`.
static func _read_layer(reader: JsonReader, key: String, map_size: Vector2i, count: int,
		also_allowed: int) -> PackedByteArray:
	var text := reader.string_field(key)
	var tiles := map_size.x * map_size.y
	if text.is_empty():
		return PackedByteArray()
	var layer := PackedByteArray()
	if text.length() == (tiles + 2) / 3 * 4 and _is_base64(text):
		layer = Marshalls.base64_to_raw(text)
	if layer.size() != tiles:
		reader.fail(key, "expected %d tiles" % tiles)
		return PackedByteArray()
	for i in tiles:
		if layer[i] >= count and layer[i] != also_allowed:
			reader.fail(key, "tile (%d, %d) has the unknown value %d" % [i % map_size.x, i / map_size.x, layer[i]])
			break
	return layer


## Checked first because the engine reports bad base64 as an engine error.
static func _is_base64(text: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(text) != null
