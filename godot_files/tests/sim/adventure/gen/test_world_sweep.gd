extends GutTest
## Every shipped template gives good maps: valid by the rules, and small as files. tools/worldgen_preview.gd --sweep runs
## many more seeds. Each template is its own test, so the suite can run them side by side.

const SEEDS := 3
const MAX_FILE_BYTES := 32 * 1024
## SHA-256 of seed 1's map. They change only with WorldGenerator.GENERATOR_VERSION: bump it, then update them.
const GOLDEN := {
	&"border_duel": "a2c467ec66cdcf05f09451369e73a27949e5ebed7b01794f12c4c95ffdca14ba",
	&"three_crowns": "f04e908e410953c7cd9c317e9453c42a2e83886825618b343abc37c62943e261",
	&"four_corners": "1f6eb1c8bad9965e4afb9599f39709458d48d71eed265e92f68b68048bce68d3",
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
