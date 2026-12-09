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


func test_obstacle_height_comes_from_terrain_type() -> void:
	assert_eq(grid.obstacle_height_at(Vector2i(2, 0)), 2)
	assert_eq(grid.obstacle_height_at(Vector2i(1, 1)), 1)
	assert_eq(grid.obstacle_height_at(Vector2i(0, 0)), 0)
