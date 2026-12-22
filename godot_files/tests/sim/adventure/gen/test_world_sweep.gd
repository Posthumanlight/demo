extends GutTest
## Every shipped template gives good maps: valid by the rules, and small as files. tools/worldgen_preview.gd --sweep runs
## many more seeds. Each template is its own test, so the suite can run them side by side.

const SEEDS := 3
const MAX_FILE_BYTES := 32 * 1024
## SHA-256 of seed 1's map. They change only with WorldGenerator.GENERATOR_VERSION: bump it, then update them.
const GOLDEN := {
	&"border_duel": "930007e38b16bafdd95c8cadc19d32a540410f17f47a356d1f19ad881400b7dc",
	&"three_crowns": "4f2742cbc219d0abdf49b04dfa790febf2f66f0d289823f8d7e71e2cc9439a23",
	&"four_corners": "367341fe3f93ca8e43d7e1063603c2a89d94827749d684fe8295da23f6998a36",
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
