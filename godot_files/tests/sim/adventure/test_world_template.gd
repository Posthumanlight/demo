extends GutTest
## World templates: strict JSON reading and the rules of strategic-map-generation.md §4. Every mistake gives a message
## that names its place, because players will write these files too.

const FOLDER := "user://test_templates"

const BORDER_DUEL := {
	"format": 1, "id": "border_duel", "name": "Border Duel", "description": "Two homelands and a contested middle.",
	"regions": [
		{"id": "west", "name": "Westmark", "at": [15, 50], "start": 1, "cities": 1, "nodes": 4,
			"theme": "grassland", "content": "home", "guard": 1},
		{"id": "middle", "name": "The Scar", "at": [50, 50], "cities": 1, "nodes": [3, 5],
			"theme": "badlands", "content": "rich", "guard": 3},
		{"id": "east", "name": "Eastmark", "at": [85, 50], "start": 2, "cities": 1, "nodes": 4,
			"theme": "grassland", "content": "home", "guard": 1},
	],
	"connections": [
		{"from": "west", "to": "middle", "crossings": 2, "guard": 3},
		{"from": "middle", "to": "east", "crossings": 2, "guard": 3},
	],
}

var _rules := AdventureRules.load_default()
## A fresh copy of the example for each test to break.
var _data: Dictionary


func before_each() -> void:
	_data = BORDER_DUEL.duplicate(true)


func after_all() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))
	if DirAccess.dir_exists_absolute(FOLDER):
		DirAccess.remove_absolute(FOLDER)


func _parse_errors() -> PackedStringArray:
	return WorldTemplateParser.parse(JSON.stringify(_data)).errors


## The rule errors of a template that is well-formed.
func _rule_errors() -> PackedStringArray:
	var result := WorldTemplateParser.parse(JSON.stringify(_data))
	assert_eq(result.errors, PackedStringArray(), "the shape is fine")
	return result.value.validate(_rules) if result.is_ok() else PackedStringArray()


func test_parses_the_border_duel_example() -> void:
	var template: WorldTemplate = WorldTemplateParser.parse(JSON.stringify(_data)).value
	assert_eq([template.id, template.name, template.player_count()], [&"border_duel", "Border Duel", 2])
	assert_eq(template.description, "Two homelands and a contested middle.")
	var middle := template.regions[1]
	assert_eq([middle.id, middle.name, middle.at, middle.start, middle.cities, middle.nodes],
			[&"middle", "The Scar", Vector2i(50, 50), 0, 1, Vector2i(3, 5)])
	assert_eq([middle.theme, middle.content, middle.guard], [&"badlands", &"rich", 3])
	assert_eq(template.regions[2].nodes, Vector2i(4, 4))
	assert_eq(template.regions[2].start, 2)
	var link := template.connections[1]
	assert_eq([link.from, link.to, link.crossings, link.guard], [1, 2, 2, 3])
	assert_eq(template.validate(_rules), PackedStringArray())


func test_other_formats_are_refused() -> void:
	_data["format"] = 2
	assert_eq(_parse_errors(), PackedStringArray(["format 2 is not supported (expected 1)"]))


func test_ids_must_be_safe_file_names() -> void:
	_data["id"] = "../evil"
	assert_eq(_parse_errors(), PackedStringArray(["id: use only a-z, 0-9 and _"]))


func test_all_errors_are_reported_together() -> void:
	_data["regions"][0].erase("theme")
	_data["regions"][0]["them"] = "grassland"
	_data["regions"][1]["at"] = [50, 101]
	_data["connections"][0]["crossings"] = 3
	assert_eq(_parse_errors(), PackedStringArray([
		"regions[0].theme: missing", "regions[0]: unknown key 'them'",
		"regions[1].at: expected 2 integers from 0 to 100",
		"connections[0].crossings: expected an integer from 1 to 2"]))


func test_connections_name_existing_regions() -> void:
	_data["connections"][0]["from"] = "wset"
	assert_eq(_parse_errors(), PackedStringArray(["connections[0].from: unknown region 'wset'"]))


func test_region_ids_are_unique() -> void:
	_data["regions"][2]["id"] = "west"
	_data["connections"].pop_back()
	assert_eq(_parse_errors(), PackedStringArray(["regions[2].id: 'west' is already used"]))


func test_a_region_is_not_connected_to_itself_or_twice() -> void:
	_data["connections"].append({"from": "east", "to": "middle", "crossings": 1, "guard": 0})
	_data["connections"].append({"from": "east", "to": "east", "crossings": 1, "guard": 0})
	assert_eq(_rule_errors(), PackedStringArray([
		"regions 'middle' and 'east' are connected twice", "region 'east' is connected to itself"]))


func test_disconnected_graph() -> void:
	_data["connections"].pop_back()
	assert_eq(_rule_errors(), PackedStringArray(["region 'east' can't be reached from 'west'"]))


func test_start_positions() -> void:
	_data["regions"][2]["start"] = 3
	assert_eq(_rule_errors(), PackedStringArray(["start positions must be 1, 2, …, found 1, 3"]))
	_data["regions"][2].erase("start")
	assert_eq(_rule_errors(), PackedStringArray(["a template needs at least 2 start regions, found 1"]))


func test_region_without_territories() -> void:
	_data["regions"][1]["cities"] = 0
	_data["regions"][1]["nodes"] = [0, 2]
	assert_eq(_rule_errors(), PackedStringArray(["region 'middle' needs at least one city or node"]))


func test_unknown_theme_and_content() -> void:
	_data["regions"][1]["theme"] = "moon"
	_data["regions"][1]["content"] = "cheese"
	assert_eq(_rule_errors(), PackedStringArray([
		"region 'middle': unknown theme 'moon'", "region 'middle': unknown content profile 'cheese'"]))


func test_start_regions_must_match() -> void:
	_data["regions"][2]["nodes"] = 5
	assert_eq(_rule_errors(), PackedStringArray(["start regions 'west' and 'east' differ in nodes"]))
	_data = BORDER_DUEL.duplicate(true)
	_data["regions"][2].merge({"cities": 2, "content": "rich", "guard": 2, "theme": "snowfield"}, true)
	assert_eq(_rule_errors(), PackedStringArray(["start regions 'west' and 'east' differ in cities, content, guard, "
			+ "travel cost of the theme"]))
	_data = BORDER_DUEL.duplicate(true)
	_data["regions"][2]["theme"] = "desert"
	assert_eq(_rule_errors(), PackedStringArray(), "another theme with the same travel cost is fine")


## Turns the example into a chain of `count` regions of the largest allowed kind (15 territories each).
func _make_large(count: int) -> void:
	for i in range(3, count):
		_data["regions"].append(BORDER_DUEL["regions"][1].duplicate())
		_data["regions"][i]["id"] = "extra_%d" % i
		_data["connections"].append({"from": "middle", "to": "extra_%d" % i, "crossings": 1, "guard": 0})
	for region: Dictionary in _data["regions"]:
		region["cities"] = 3
		region["nodes"] = [2, 12]


func test_map_must_not_be_too_large() -> void:
	_make_large(8)
	assert_eq(_rule_errors(), PackedStringArray(["the map could be 208 tiles wide, at most 192 are allowed"]))


func test_too_many_territories() -> void:
	var content := AdventureContent.load_from(AdventureRules.ROOT)
	content.tuning = content.tuning.duplicate()
	content.tuning.node_tiles = 40
	content.tuning.city_tiles = 40
	_rules = AdventureRules.create(content).value
	_make_large(17)
	assert_eq(_rule_errors(), PackedStringArray(["the map could have 255 territories, at most 254 are allowed"]))
	_rules = AdventureRules.load_default()


func test_field_limits() -> void:
	_data["regions"][0]["cities"] = 4
	_data["regions"][1]["nodes"] = 13
	_data["regions"][2]["guard"] = 6
	assert_eq(_parse_errors(), PackedStringArray([
		"regions[0].cities: expected an integer from 0 to 3",
		"regions[1].nodes: expected an integer or [min, max] from 0 to 12",
		"regions[2].guard: expected an integer from 0 to 5"]))


func test_library_loads_the_shipped_templates() -> void:
	var result := WorldTemplateLibrary.load_all(WorldTemplateLibrary.DEFAULT_DIR, _rules)
	assert_eq(result.errors, PackedStringArray())
	assert_eq(result.value.keys(), [&"border_duel", &"four_corners", &"three_crowns"])
	var counts: Array = result.value.values().map(func(t: WorldTemplate) -> int: return t.player_count())
	assert_eq(counts, [2, 4, 3])
	var regions: Array = result.value.values().map(func(t: WorldTemplate) -> int: return t.regions.size())
	assert_eq(regions, [3, 9, 7])


func test_library_errors_name_the_file() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_data["regions"][0]["gaurd"] = 1
	FileAccess.open(FOLDER + "/border_duel.json", FileAccess.WRITE).store_string(JSON.stringify(_data))
	_data = BORDER_DUEL.duplicate(true)
	_data["connections"].pop_back()
	FileAccess.open(FOLDER + "/other.json", FileAccess.WRITE).store_string(JSON.stringify(_data))
	assert_eq(WorldTemplateLibrary.load_all(FOLDER, _rules).errors, PackedStringArray([
		"border_duel.json: regions[0]: unknown key 'gaurd'",
		"other.json: the id 'border_duel' must match the file name",
		"other.json: region 'east' can't be reached from 'west'"]))
