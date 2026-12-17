extends GutTest
## Golden maps of the shipped presets (docs/design/procedural-battle-maps.md §10): seeds 1, 2, 3 per preset at
## SMALL with max_footprint 2 and the plains biome. The values below were OBSERVED once (re-pinned for
## GENERATOR_VERSION 2: the M9.1 site slots, the varied flanks block and its edge lanes) and pinned, not derived by
## hand. A change here is a change of the generator's output: bump
## MapGenerator.GENERATOR_VERSION (and re-pin) when it is intended. On a mismatch the test prints the observed
## literal to paste.
## Rows are GeneratedBattleMap.preview_rows(): terrain, `1`/`2` deploy zones, `A`.. objective sites.

const PRESETS_DIR := "res://data/mapgen/presets/"
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"
const SEEDS: Array[int] = [1, 2, 3]
const FOOTPRINT := 2

## preset id -> seed -> {"attempt", "fallback", "rows", "sites": [[x, y, role], ...]}.
const GOLDEN := {
	"open": {
		1: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11.........www.22",
				"11.....A....w,.22",
				"11...........,.22",
				"11.............22",
				"11........,....22",
				"11.............22",
				"11......B......22",
				"11.............22",
				"11....,........22",
				"11.............22",
				"11.,...........22",
				"11.,w....C.....22",
				"11.www.........22",
			],
			"sites": [[7, 1, "field"], [8, 6, "centre"], [9, 11, "field"]],
		},
		2: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11............,22",
				"11,....A...,w,.22",
				"11.,......,...,22",
				"11........w...w22",
				"11........,...,22",
				"11.........,w,.22",
				"11..,...B...,..22",
				"11.,w,.........22",
				"11,...,........22",
				"11w...w........22",
				"11,...,......,.22",
				"11.,w,...C....,22",
				"11,............22",
			],
			"sites": [[7, 1, "field"], [8, 6, "centre"], [9, 11, "field"]],
		},
		3: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11..W..........22",
				"11..,..A.......22",
				"11.............22",
				"11..,..........22",
				"11.,...........22",
				"11.............22",
				"11..,...B...,..22",
				"11.............22",
				"11...........,.22",
				"11..........,..22",
				"11.............22",
				"11.......C..,..22",
				"11..........W..22",
			],
			"sites": [[7, 1, "field"], [8, 6, "centre"], [9, 11, "field"]],
		},
	},
	"chokepoints": {
		1: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11.WWWW...WWWW.22",
				"11..WW.....WW,.22",
				"11..........,..22",
				"11..WW.....WW..22",
				"11..WW.....WW..22",
				"11..WW.........22",
				"11......A......22",
				"11.........WW..22",
				"11..WW.....WW..22",
				"11..WW.....WW..22",
				"11..,..........22",
				"11.,WW.....WW..22",
				"11.WWWW...WWWW.22",
			],
			"sites": [[8, 6, "centre"]],
		},
		2: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11.........WW..22",
				"11.............22",
				"11,.WW.....WW..22",
				"11.........WW..22",
				"11..WW.........22",
				"11..WW.........22",
				"11,.WW..A..WW.,22",
				"11.........WW..22",
				"11.........WW..22",
				"11..WW.........22",
				"11..WW.....WW.,22",
				"11.............22",
				"11..WW.........22",
			],
			"sites": [[8, 6, "centre"]],
		},
		3: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11..WW....WWWW.22",
				"11..,......WW..22",
				"11..WW.........22",
				"11..WW.....WW..22",
				"11.,WW.....WW..22",
				"11..WW.........22",
				"11..,...A...,..22",
				"11.........WW..22",
				"11..WW.....WW,.22",
				"11..WW.....WW..22",
				"11.........WW..22",
				"11..WW......,..22",
				"11.WWWW....WW..22",
			],
			"sites": [[8, 6, "centre"]],
		},
	},
	"flanks": {
		1: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11....A........22",
				"11.............22",
				"11.............22",
				"11.WWWWWW......22",
				"11.WWWWWWWWW...22",
				"11.WWWWWWWWWW..22",
				"11..WWWWWWWWW..22",
				"11..WWWWWWWWWW.22",
				"11...WWWWWWWWW.22",
				"11......WWWWWW.22",
				"11.............22",
				"11.............22",
				"11........B....22",
			],
			"sites": [[6, 0, "lane"], [10, 12, "lane"]],
		},
		2: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11.....A.......22",
				"11.............22",
				"11,............22",
				"11.WWWWW.......22",
				"11.WWWWWW..W...22",
				"11..WWWWWWWWW..22",
				"11..WWWWWWWWW..22",
				"11..WWWWWWWWW..22",
				"11...W..WWWWWW.22",
				"11.......WWWWW.22",
				"11............,22",
				"11.............22",
				"11.......B.....22",
			],
			"sites": [[7, 0, "lane"], [9, 12, "lane"]],
		},
		3: {
			"attempt": 0,
			"fallback": false,
			"rows": [
				"11...A.........22",
				"11.............22",
				"11.............22",
				"11........W....22",
				"11.,WWWWWWWW...22",
				"11..WWWWWWWWW..22",
				"11.WWWWWWWWWWW.22",
				"11..WWWWWWWWW..22",
				"11...WWWWWWWW,.22",
				"11....W........22",
				"11.............22",
				"11.............22",
				"11.........B...22",
			],
			"sites": [[5, 0, "lane"], [11, 12, "lane"]],
		},
	},
}

var _rules: RulesData = RulesData.load_default()
var _generator := MapGenerator.new(_rules, Pathfinder.new(MovementRulesFactory.new()))
var _biome: MapGenBiome = load(BIOME_PATH)


func test_open_golden_seeds() -> void:
	_check_golden("open")


func test_chokepoints_golden_seeds() -> void:
	_check_golden("chokepoints")


func test_flanks_golden_seeds() -> void:
	_check_golden("flanks")


func test_preview_rows_overlay_terrain_zones_and_sites() -> void:
	var b := MapGenFixtures.biome()
	var palette: Array[TerrainDef] = [b.open, b.rough, b.low_obstacle, b.high_obstacle, b.water]
	var result := GeneratedBattleMap.new()
	result.biome = b
	result.map = BattleMapDef.create(7, 2, palette, PackedByteArray([0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	var west: Array[Vector2i] = [Vector2i(0, 1)]
	var east: Array[Vector2i] = [Vector2i(6, 1)]
	result.deploy_zones = [{"sides": PackedInt32Array([1]), "cells": west},
			{"sides": PackedInt32Array([2]), "cells": east}]
	for cell in [Vector2i(5, 0), Vector2i(3, 1)]:
		var site := GeneratedSite.new()
		site.cell = cell
		result.sites.append(site)
	assert_eq(result.preview_rows(), PackedStringArray([".,wW~A.", "1..B..2"]))


func test_generation_is_repeatable() -> void:
	for id in GOLDEN:
		var a := _generate(id, 1)
		var b := _generate(id, 1)
		assert_eq(a.to_dict(), b.to_dict(), "%s: the same request twice gives the same map" % id)


# --- helpers ------------------------------------------------------------------------------------

func _check_golden(id: String) -> void:
	var pinned: Dictionary = GOLDEN[id]
	for seed_value in SEEDS:
		var result := _generate(id, seed_value)
		var observed := _observed(result)
		var expected: Dictionary = pinned.get(seed_value, {})
		if observed != expected:
			gut.p("observed %s seed %d (paste into GOLDEN):\n%s" % [id, seed_value, _literal(seed_value, observed)])
		assert_eq(observed["rows"], expected.get("rows"), "%s seed %d: rows" % [id, seed_value])
		assert_eq(observed["sites"], expected.get("sites"), "%s seed %d: sites" % [id, seed_value])
		assert_eq(observed["attempt"], expected.get("attempt"), "%s seed %d: attempt" % [id, seed_value])
		assert_eq(observed["fallback"], expected.get("fallback"), "%s seed %d: fallback" % [id, seed_value])
		_check_zones(result, expected.get("rows", []), "%s seed %d" % [id, seed_value])
		_check_point_symmetric(result, "%s seed %d" % [id, seed_value])


func _generate(id: String, seed_value: int) -> GeneratedBattleMap:
	var preset: MapGenPreset = load(PRESETS_DIR + id + ".tres")
	return _generator.generate(MapGenRequest.simple(preset, _biome, MapSizeClass.SMALL, FOOTPRINT, seed_value))


func _observed(result: GeneratedBattleMap) -> Dictionary:
	var sites: Array = []
	for site in result.sites:
		sites.append([site.cell.x, site.cell.y, String(site.role)])
	return {
		"attempt": result.attempt,
		"fallback": result.used_fallback,
		"rows": Array(result.preview_rows()),
		"sites": sites,
	}


## The zones' cells are exactly the pinned rows' `1` / `2` cells, and each zone belongs to its alliance.
func _check_zones(result: GeneratedBattleMap, rows: Array, label: String) -> void:
	assert_eq(result.deploy_zones.size(), 2, label)
	for slot in result.deploy_zones.size():
		var mark := str(slot + 1)
		var pinned: Array = []
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == mark:
					pinned.append(Vector2i(x, y))
		var cells: Array = result.deploy_zones[slot]["cells"].duplicate()
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		assert_eq(cells, pinned, "%s: zone %d cells" % [label, slot])
		assert_eq(result.deploy_zones[slot]["sides"], PackedInt32Array([slot + 1]), "%s: zone %d sides" % [label, slot])


func _check_point_symmetric(result: GeneratedBattleMap, label: String) -> void:
	var map := result.map
	for y in map.height:
		for x in map.width:
			var a := map.terrain_at(Vector2i(x, y))
			var b := map.terrain_at(Vector2i(map.width - 1 - x, map.height - 1 - y))
			if a != b:
				fail_test("%s: (%d, %d) differs from its image" % [label, x, y])
				return


func _literal(seed_value: int, observed: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("\t\t%d: {" % seed_value)
	lines.append("\t\t\t\"attempt\": %d," % observed["attempt"])
	lines.append("\t\t\t\"fallback\": %s," % ("true" if observed["fallback"] else "false"))
	lines.append("\t\t\t\"rows\": [")
	for row: String in observed["rows"]:
		lines.append("\t\t\t\t\"%s\"," % row)
	lines.append("\t\t\t],")
	var sites := PackedStringArray()
	for s: Array in observed["sites"]:
		sites.append("[%d, %d, \"%s\"]" % [s[0], s[1], s[2]])
	lines.append("\t\t\t\"sites\": [%s]," % ", ".join(sites))
	lines.append("\t\t},")
	return "\n".join(lines)
