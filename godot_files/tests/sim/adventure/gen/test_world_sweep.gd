extends GutTest
## Every shipped template gives good maps: valid by the rules, and small as files. tools/worldgen_preview.gd --sweep runs
## many more seeds. Each template is its own test, so the suite can run them side by side.

const SEEDS := 3
const MAX_FILE_BYTES := 32 * 1024
## SHA-256 of seed 1's map. They change only with WorldGenerator.GENERATOR_VERSION: bump it, then update them.
const GOLDEN := {
	&"border_duel": "0070eb95c1b3330c2980f2fce97703d004085a1c509ef300bce7fe77b0b9bdc0",
	&"three_crowns": "a4c723018fdf525454c46314632f2388d90a17dc18ef35bbe88975c667e88f05",
	&"four_corners": "513c853358cd88d6a26dc28b123a1affb7ff724f60b9ae6c11977bc0a3efcc50",
}

var _rules := AdventureRules.load_default()


func _sweep(id: StringName) -> void:
	var generator := WorldGenerator.new(_rules)
	var template := WorldGenFixtures.shipped(id, _rules)
	for seed_value in range(1, SEEDS + 1):
		var result := generator.generate(WorldGenRequest.create(template, seed_value))
		assert_eq(result.errors, PackedStringArray())
		var map: AdventureMapDef = result.value.map
		assert_eq(AdventureMapValidator.validate(map, _rules), PackedStringArray(), "seed %d" % seed_value)
		assert_eq(map.regions.size(), template.regions.size())
		if seed_value == 1:
			assert_eq(AdventureMapCodec.content_hash(map), GOLDEN[id], "golden map")
			assert_lt(AdventureMapCodec.encode(map).size(), MAX_FILE_BYTES)


func test_border_duel() -> void:
	_sweep(&"border_duel")


func test_three_crowns() -> void:
	_sweep(&"three_crowns")


func test_four_corners() -> void:
	_sweep(&"four_corners")
