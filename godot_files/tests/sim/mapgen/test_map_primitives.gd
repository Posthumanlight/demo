extends GutTest
## Generation primitives (docs/design/procedural-battle-maps.md §4.1, §5.2, §5.4, §5.5): seed hashing, integer
## noise, symmetry groups, the symmetric canvas and the biome.

const SIZE := Vector2i(17, 13)
const EXTREME_SEEDS: Array[int] = [0, -1, 9223372036854775807]

var _biome: MapGenBiome


func before_each() -> void:
	_biome = MapGenBiome.new()
	_biome.id = &"plains"
	_biome.open = TerrainDef.create(&"open", true, 1)
	_biome.rough = TerrainDef.create(&"rough", true, 2)
	_biome.low_obstacle = TerrainDef.create(&"low_wall", false, 1)
	_biome.high_obstacle = TerrainDef.create(&"high_wall", false, 1, TerrainDef.Sight.BLOCKS)
	_biome.water = TerrainDef.create(&"water", false, 1)


func _groups() -> Array:
	return [PointSymmetry.new(), MirrorSymmetry.new()]


# --- MapGenRandom -----------------------------------------------------------------------------

func test_seed_for_is_deterministic_and_attempts_differ() -> void:
	for s in EXTREME_SEEDS:
		var seen := {}
		for attempt in 8:
			var a := MapGenRandom.seed_for(s, attempt)
			assert_eq(a, MapGenRandom.seed_for(s, attempt), "seed %d attempt %d" % [s, attempt])
			seen[a] = true
		assert_eq(seen.size(), 8, "attempts of seed %d differ" % s)


func test_map_gen_random_sequences_repeat_and_count_draws() -> void:
	var a := MapGenRandom.new(5, 2)
	var b := MapGenRandom.new(5, 2)
	var c := MapGenRandom.new(5, 3)
	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	var seq_c: Array[int] = []
	for i in 12:
		seq_a.append(a.roll(0, 1000))
		seq_b.append(b.roll(0, 1000))
		seq_c.append(c.roll(0, 1000))
	assert_eq(seq_a, seq_b)
	assert_ne(seq_a, seq_c)
	assert_eq(a.draws, 12)
	a.chance(50)
	assert_eq(a.draws, 13)


func test_chance_bounds() -> void:
	var r := MapGenRandom.new(1, 0)
	for i in 20:
		assert_false(r.chance(0))
		assert_true(r.chance(100))


# --- IntNoise ---------------------------------------------------------------------------------

func test_hash3_is_non_negative_30_bit_and_stable() -> void:
	for s in EXTREME_SEEDS:
		var h := IntNoise.hash3(s, -3, 7, 1)
		assert_true(h >= 0 and h < (1 << 30))
		assert_eq(h, IntNoise.hash3(s, -3, 7, 1))
	assert_ne(IntNoise.hash3(1, 0, 0, 0), IntNoise.hash3(1, 1, 0, 0))
	assert_ne(IntNoise.hash3(1, 0, 0, 0), IntNoise.hash3(1, 0, 0, 1))


func test_noise_value_stays_in_range() -> void:
	for s in EXTREME_SEEDS:
		for y in 13:
			for x in 17:
				var v := IntNoise.value(s, Vector2i(x, y), 4, 0)
				assert_true(v >= 0 and v <= 1023, "value %d" % v)


func test_noise_field_is_row_major_and_in_range() -> void:
	var f := IntNoise.field(1, SIZE, 4, 2)
	assert_eq(f.size(), SIZE.x * SIZE.y)
	for v in f:
		assert_true(v >= 0 and v <= 1023)
	assert_eq(f, IntNoise.field(1, SIZE, 4, 2))
	assert_ne(f, IntNoise.field(2, SIZE, 4, 2))


func test_noise_golden_values() -> void:
	# Observed once from the implementation and pinned (an integer-hash change shows up here).
	assert_eq(IntNoise.value(1, Vector2i(0, 0), 4, 0), GOLDEN_0_0)
	assert_eq(IntNoise.value(1, Vector2i(5, 3), 4, 0), GOLDEN_5_3)


## A field is exactly the weighted mean of its octaves' values, cell by cell (big maps rely on `field` being fast,
## so it may not hash per cell; this pins that the result stays the same).
func test_noise_field_equals_value_per_cell() -> void:
	var size := Vector2i(33, 21)
	for s: int in [0, -1, 7]:
		var expected := PackedInt32Array()
		for y in size.y:
			for x in size.x:
				var cell := Vector2i(x, y)
				expected.append((IntNoise.value(s, cell, 5, 0) * 2 + IntNoise.value(s, cell, 2, 1)) / 3)
		assert_eq(IntNoise.field(s, size, 5, 2), expected, "seed %d" % s)


const GOLDEN_0_0 := 910
const GOLDEN_5_3 := 300


# --- Symmetry ---------------------------------------------------------------------------------

func test_symmetry_orbits_are_closed_and_contain_the_cell() -> void:
	for sym: MapSymmetry in _groups():
		for y in SIZE.y:
			for x in SIZE.x:
				var cell := Vector2i(x, y)
				var orbit := sym.images(cell, SIZE)
				assert_true(orbit.has(cell))
				var rep := sym.representative(cell, SIZE)
				for img in orbit:
					assert_eq(sym.images(img, SIZE), orbit, "orbit closed")
					assert_true(rep.y < img.y or (rep.y == img.y and rep.x <= img.x), "rep is minimum")


func test_symmetry_fixed_cells() -> void:
	assert_eq(PointSymmetry.new().images(Vector2i(8, 6), SIZE), [Vector2i(8, 6)])
	assert_eq(PointSymmetry.new().images(Vector2i(0, 0), SIZE), [Vector2i(0, 0), Vector2i(16, 12)])
	for y in SIZE.y:
		assert_eq(MirrorSymmetry.new().images(Vector2i(8, y), SIZE), [Vector2i(8, y)])
	assert_eq(MirrorSymmetry.new().images(Vector2i(2, 5), SIZE), [Vector2i(2, 5), Vector2i(14, 5)])


func test_slot_image_swaps_two_slots() -> void:
	for sym: MapSymmetry in _groups():
		assert_eq(sym.slot_image(0), 1)
		assert_eq(sym.slot_image(1), 0)


# --- Canvas -----------------------------------------------------------------------------------

func test_canvas_writes_are_orbit_writes() -> void:
	for sym: MapSymmetry in _groups():
		var canvas := MapCanvas.new(SIZE, sym)
		canvas.write_terrain(Vector2i(2, 3), TerrainRole.HIGH_OBSTACLE)
		canvas.write_terrain(Vector2i(10, 1), TerrainRole.WATER)
		canvas.write_role(Vector2i(1, 11), CellRole.LANE)
		for cell in canvas.cells():
			for img in sym.images(cell, SIZE):
				assert_eq(canvas.terrain_at(cell), canvas.terrain_at(img))
				assert_eq(canvas.role_at(cell), canvas.role_at(img))
		assert_eq(canvas.terrain_at(Vector2i(2, 3)), TerrainRole.HIGH_OBSTACLE)
		assert_true(canvas.is_protected(Vector2i(1, 11)))
		assert_false(canvas.is_protected(Vector2i(2, 3)))


func test_canvas_defaults_cells_and_representatives() -> void:
	var canvas := MapCanvas.new(SIZE, PointSymmetry.new())
	assert_eq(canvas.cells().size(), 17 * 13)
	assert_eq(canvas.cells()[1], Vector2i(1, 0))
	assert_eq(canvas.representatives().size(), (17 * 13 + 1) / 2)
	assert_eq(canvas.role_at(Vector2i(4, 4)), CellRole.FREE)
	assert_eq(canvas.terrain_at(Vector2i(4, 4)), TerrainRole.OPEN)
	for role in [CellRole.DEPLOY, CellRole.OBJECTIVE, CellRole.LANE, CellRole.KEEP_OPEN]:
		canvas.write_role(Vector2i(3, 3), role)
		assert_true(canvas.is_protected(Vector2i(3, 3)))
	canvas.write_role(Vector2i(3, 3), CellRole.BARRIER)
	assert_false(canvas.is_protected(Vector2i(3, 3)))


func test_to_ascii_uses_the_terrain_legend() -> void:
	var canvas := MapCanvas.new(Vector2i(5, 1), MirrorSymmetry.new())
	canvas.write_terrain(Vector2i(0, 0), TerrainRole.ROUGH)
	canvas.write_terrain(Vector2i(1, 0), TerrainRole.LOW_OBSTACLE)
	canvas.write_terrain(Vector2i(2, 0), TerrainRole.WATER)
	assert_eq(canvas.to_ascii(), PackedStringArray([",w~w,"]))
	canvas.write_terrain(Vector2i(2, 0), TerrainRole.HIGH_OBSTACLE)
	assert_eq(canvas.to_ascii(), PackedStringArray([",wWw,"]))


func test_to_map_def_validates_and_round_trips() -> void:
	var rows := PackedStringArray(["..,,w", "~W..,", ",...."])
	var canvas := MapCanvas.from_ascii(rows, PointSymmetry.new())
	assert_eq(canvas.to_ascii(), rows)
	var map := canvas.to_map_def(_biome)
	assert_eq(map.validate(), PackedStringArray())
	assert_eq(map.width, 5)
	assert_eq(map.height, 3)
	# Palette: only used terrains, in order of first appearance (row-major), like AsciiMapParser.
	assert_eq(map.terrain_types.size(), 5)
	assert_eq(map.terrain_types[0], _biome.open)
	assert_eq(map.terrain_types[1], _biome.rough)
	assert_eq(map.terrain_types[2], _biome.low_obstacle)
	assert_eq(map.terrain_at(Vector2i(0, 1)), _biome.water)
	assert_eq(map.terrain_at(Vector2i(1, 1)), _biome.high_obstacle)
	assert_eq(map.terrain_at(Vector2i(4, 0)), _biome.low_obstacle)


func test_palette_holds_only_used_terrains() -> void:
	var canvas := MapCanvas.from_ascii(PackedStringArray(["W.", ".."]), PointSymmetry.new())
	var map := canvas.to_map_def(_biome)
	assert_eq(map.terrain_types.size(), 2)
	assert_eq(map.terrain_types[0], _biome.high_obstacle)
	assert_eq(map.validate(), PackedStringArray())


# --- Biome ------------------------------------------------------------------------------------

func test_biome_maps_roles_and_water_falls_back() -> void:
	assert_eq(_biome.terrain_for(TerrainRole.ROUGH), _biome.rough)
	assert_eq(_biome.terrain_for(TerrainRole.WATER), _biome.water)
	assert_eq(_biome.validate(), PackedStringArray())
	_biome.water = null
	assert_eq(_biome.terrain_for(TerrainRole.WATER), _biome.high_obstacle)
	assert_eq(_biome.validate(), PackedStringArray())
	_biome.rough = null
	assert_false(_biome.validate().is_empty())
