extends GutTest
## Every shipped template gives good maps: valid by the rules, and small as files. tools/worldgen_preview.gd --sweep runs
## many more seeds. Each template is its own test, so the suite can run them side by side.

const SEEDS := 3
const MAX_FILE_BYTES := 32 * 1024
## SHA-256 of seed 1's map. They change only with WorldGenerator.GENERATOR_VERSION: bump it, then update them.
const GOLDEN := {
	&"border_duel": "a379781449e849c534fd819f5bd02c10fe274075d3e6d42ef68da01752cb93f1",
	&"three_crowns": "f401cf60a9077685789319f83a09c9e6d04e56f676f47c09b60d802d22b31d17",
	&"four_corners": "a5ba0ea20125e25b40e00a0f54a956a74907f47d7013252111cca4bd8d34e0b5",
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
