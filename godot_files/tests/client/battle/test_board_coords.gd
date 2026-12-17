extends GutTest
## BoardCoords: grid <-> world mapping of the battle board.


func test_board_rect_covers_the_grid_on_the_ground() -> void:
	var rows: Array = []
	for y in 8:
		rows.append("............")
	var state := BattleBuilder.new().map(rows).unit(0, Vector2i(0, 0)).unit(1, Vector2i(11, 7)).build()
	assert_eq(BoardCoords.board_rect(state.grid), Rect2(0, 0, 12, 8))
