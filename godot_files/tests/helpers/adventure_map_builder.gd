class_name AdventureMapBuilder
extends RefCounted
## Fluent builder for adventure maps in tests (test-only). Usage:
##   AdventureMapBuilder.new(rules).features(rows).territories(rows).region(&"home", "AB")
##       .object(&"city", Vector2i(3, 2)).link("A", "B").build()
## Feature rows use the docs' legend: ^ mountain, ~ water, = road, and f dense forest, r ruins; any other character is
## grass, so a map can be drawn with its objects (AdventureMapAscii.feature_rows gives the same picture back). Territory
## rows: A = territory 0, B = 1…, anything else = no territory. Objects and guards share the ids 1, 2, 3… in the order
## they are added. An object belongs to the territory of its visit tile.

const TERRAIN := {"^": &"mountain", "~": &"water", "=": &"road", "f": &"dense_forest", "r": &"ruins"}
const DOC_FEATURES: Array[String] = [
	"^^^^^^^^^^^^^^^^^^^^^^^^",
	"^.........^............^",
	"^..NN.....^.....$$.....^",
	"^..NN....==..NN..v.....^",
	"^..e..====...NN........^",
	"^....=....^..e.........^",
	"^^^^=^^^^^^^...........^",
	"^...=......^...........^",
	"^..NN=......=..NNNNN..g^",
	"^..NN=========.NNNNN..^^",
	"^..e.........^.NNNNN...^",
	"^............^.NNNNN...^",
	"^............^.NNNNN...^",
	"^............^...e.....^",
	"^............^.........^",
	"^^^^^^^^^^^^^^^^^^^^^^^^",
]
const CROSSING_FEATURES: Array[String] = [
	"^^^^^^^^^^^^^^^^^^^^",
	"^......^^^^........^",
	"^.NN...^^^^..NNNNN.^",
	"^.NN..xxxxxx.NNNNN.^",
	"^.e...xxgxxx.NNNNN.^",
	"^.....xxxxxx.NNNNN.^",
	"^......^^^^..NNNNN.^",
	"^......^^^^....e...^",
	"^^^^^^^^^^^^^^^^^^^^",
]

var _rules: AdventureRules
var _map := AdventureMapDef.new()
var _next_id := 1


func _init(rules: AdventureRules) -> void:
	_rules = rules
	_map.name = "Test map"
	_map.terrain_ids = [&"grass", &"road", &"mountain", &"water", &"dense_forest", &"ruins"]


## The worked example of adventure-map.md §7 (territories A-D = 0-3), with a gold mine as B's site and the exit to the
## other region walled off.
static func doc_example(rules: AdventureRules) -> AdventureMapDef:
	return new(rules).features(DOC_FEATURES).territories([
		"^^^^^^^^^^^^^^^^^^^^^^^^",
		"^AAAAAAAAA^BBBBBBBBBBBB^",
		"^AAAAAAAAA^BBBBBBBBBBBB^",
		"^AAAAAAAAAABBBBBBBBBBBB^",
		"^AAAAAAAAAABBBBBBBBBBBB^",
		"^AAAAAAAAA^BBBBBBBBBBBB^",
		"^^^^A^^^^^^^BBBBBBBBBBB^",
		"^CCCCCCCCCC^DDDDDDDDDDD^",
		"^CCCCCCCCCCCDDDDDDDDDDD^",
		"^CCCCCCCCCCCDDDDDDDDDD^^",
		"^CCCCCCCCCCCC^DDDDDDDDD^",
		"^CCCCCCCCCCCC^DDDDDDDDD^",
		"^CCCCCCCCCCCC^DDDDDDDDD^",
		"^CCCCCCCCCCCC^DDDDDDDDD^",
		"^CCCCCCCCCCCC^DDDDDDDDD^",
		"^^^^^^^^^^^^^^^^^^^^^^^^",
	]).region(&"r2", "ABCD", 1) \
		.object(&"control_node", Vector2i(3, 2)).object(&"control_node", Vector2i(13, 3)) \
		.object(&"control_node", Vector2i(3, 8)).object(&"city", Vector2i(15, 8)) \
		.object(&"gold_mine", Vector2i(16, 2)).guard(Vector2i(22, 8), 100) \
		.link("A", "B").link("A", "C").link("B", "D").link("C", "D").build()


## Two one-territory regions (A with a control node, B with a city) joined by one corridor 3 wide and 6 long, closed by
## the guard on its centre.
static func crossing_example(rules: AdventureRules) -> AdventureMapDef:
	return new(rules).features(CROSSING_FEATURES).territories([
		"^^^^^^^^^^^^^^^^^^^^",
		"^AAAAAA^^^^BBBBBBBB^",
		"^AAAAAA^^^^BBBBBBBB^",
		"^AAAAAAAABBBBBBBBBB^",
		"^AAAAAAAABBBBBBBBBB^",
		"^AAAAAAAABBBBBBBBBB^",
		"^AAAAAA^^^^BBBBBBBB^",
		"^AAAAAA^^^^BBBBBBBB^",
		"^^^^^^^^^^^^^^^^^^^^",
	]).region(&"west", "A", 1).region(&"east", "B", 2) \
		.object(&"control_node", Vector2i(2, 2)).object(&"city", Vector2i(13, 2)) \
		.guard(Vector2i(8, 4), 600).crossing("A", "B", Rect2i(6, 3, 6, 3), Vector2i(8, 4)).build()


func features(rows: Array[String]) -> AdventureMapBuilder:
	_map.size = Vector2i(rows[0].length(), rows.size())
	for row in rows:
		for mark in row:
			_map.terrain.append(_map.terrain_ids.find(TERRAIN.get(mark, &"grass")))
	return self


func territories(rows: Array[String]) -> AdventureMapBuilder:
	for row in rows:
		for mark in row:
			_map.territory.append(_territory(mark) if mark >= "A" and mark <= "Z" else AdventureMapDef.NO_TERRITORY)
	return self


## Letters must follow on from the previous region's (region "AB", then region "CD").
func region(id: StringName, letters: String, start := 0) -> AdventureMapBuilder:
	var def := AdventureRegion.new()
	def.id = id
	def.name = String(id).capitalize()
	def.theme = &"grassland"
	def.content = &"home"
	def.guard_level = 1
	def.start_slot = start
	_map.regions.append(def)
	for letter in letters:
		assert(_territory(letter) == _map.territories.size(), "territory letters must be in order")
		var part := AdventureTerritory.new()
		part.region = _map.regions.size() - 1
		_map.territories.append(part)
	return self


func object(def_id: StringName, anchor: Vector2i) -> AdventureMapBuilder:
	var def := _rules.object_def(def_id)
	var placed := AdventureObject.new()
	placed.id = _take_id()
	placed.def_id = def_id
	placed.anchor = anchor
	placed.territory = _map.territory_at(def.entrance_cell(anchor))
	_map.objects.append(placed)
	if def.is_node():
		_map.territories[placed.territory].node_id = placed.id
	return self


func guard(cell: Vector2i, strength: int, object_id := 0) -> AdventureMapBuilder:
	var placed := AdventureGuard.new()
	placed.id = _take_id()
	placed.cell = cell
	placed.strength = strength
	placed.object_id = object_id
	_map.guards.append(placed)
	return self


func link(a: String, b: String) -> AdventureMapBuilder:
	_map.links.append(TerritoryLink.open(_territory(a), _territory(b)))
	return self


## A crossing through `area`, guarded by the guard standing on `centre` (if any).
func crossing(a: String, b: String, area: Rect2i, centre: Vector2i) -> AdventureMapBuilder:
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			cells.append(Vector2i(x, y))
	var made := TerritoryLink.crossing(_territory(a), _territory(b), cells, centre)
	if _map.guard_at(centre) != null:
		made.guard_id = _map.guard_at(centre).id
	_map.links.append(made)
	return self


func build() -> AdventureMapDef:
	return _map


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


static func _territory(letter: String) -> int:
	return letter.unicode_at(0) - "A".unicode_at(0)
