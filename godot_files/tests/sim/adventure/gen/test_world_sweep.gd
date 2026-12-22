extends GutTest
## Every shipped template gives good maps: valid by the rules, and small as files. tools/worldgen_preview.gd --sweep runs
## many more seeds. Each template is its own test, so the suite can run them side by side.

const SEEDS := 3
const MAX_FILE_BYTES := 32 * 1024
## SHA-256 of seed 1's map. They change only with WorldGenerator.GENERATOR_VERSION: bump it, then update them.
const GOLDEN := {
	&"border_duel": "77eaac13e75ad147ff829b8c5e4e96803a6a9a09aa76a0676c36d43dbc6bbb6c",
	&"three_crowns": "e372e1c29169e2f4203d4a895e11969870e6e072964fde1cc5848b79d367b4ab",
	&"four_corners": "1a018f46aa1622b880d6e43ab81f6ad8eafd7a9a159ec8b1c965f5293bd0481f",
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
