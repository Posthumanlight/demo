extends GutTest

var b := BattleBuilder.new()
var grid: BattleGrid


func before_each() -> void:
	b = BattleBuilder.new()
	var m: BattleMapDef = AsciiMapParser.parse(PackedStringArray([".,W", "~w."]), b.legend()).value
	grid = BattleGrid.new(m)


func test_size() -> void:
	assert_eq(grid.width, 3)
	assert_eq(grid.height, 2)


func test_in_bounds() -> void:
	assert_true(grid.in_bounds(Vector2i(2, 1)))
	assert_false(grid.in_bounds(Vector2i(3, 0)))
	assert_false(grid.in_bounds(Vector2i(0, -1)))


func test_footprint_in_bounds() -> void:
	assert_true(grid.footprint_in_bounds(Vector2i(1, 0), 2))
	assert_false(grid.footprint_in_bounds(Vector2i(2, 0), 2))
	assert_false(grid.footprint_in_bounds(Vector2i(-1, 0), 1))


func test_terrain_lookup() -> void:
	assert_eq(grid.terrain_at(Vector2i(1, 0)).id, &"rough")
	assert_eq(grid.terrain_at(Vector2i(0, 1)).id, &"water")


func test_passable_is_false_out_of_bounds_and_on_obstacles() -> void:
	assert_true(grid.is_passable(Vector2i(0, 0)))
	assert_false(grid.is_passable(Vector2i(2, 0)))
	assert_false(grid.is_passable(Vector2i(0, 1)))
	assert_false(grid.is_passable(Vector2i(9, 9)))


func test_sight_comes_from_terrain_type() -> void:
	var m: BattleMapDef = AsciiMapParser.parse(PackedStringArray([".W", "w^"]), b.legend()).value
	var g := BattleGrid.new(m)
	assert_true(g.blocks_sight(Vector2i(1, 0)), "high wall blocks")
	assert_false(g.blocks_sight(Vector2i(0, 1)), "low wall is see-through")
	assert_false(g.blocks_sight(Vector2i(0, 0)), "open")
	assert_false(g.blocks_sight(Vector2i(1, 1)), "forest doesn't block a passing line")
	assert_true(g.conceals(Vector2i(1, 1)), "forest conceals")
	assert_false(g.conceals(Vector2i(0, 0)))
	assert_false(g.conceals(Vector2i(1, 0)))
	assert_false(g.blocks_sight(Vector2i(5, 5)), "off the board never blocks")
	assert_false(g.conceals(Vector2i(-1, 0)), "off the board never conceals")
