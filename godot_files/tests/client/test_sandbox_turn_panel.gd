extends GutTest
## The right HUD column (turn order, abilities, End turn) scrolls like the left one, so nothing is cropped
## off a short screen, and it is only as tall as its content, so taps below it reach the board.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox


func before_each() -> void:
	sandbox = SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_process_frames(2)


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func test_turn_panel_sits_in_a_scroll_column_on_the_right() -> void:
	var hud := _hud()
	var scroll := hud._right_scroll
	assert_not_null(scroll)
	assert_true(scroll.is_ancestor_of(hud._end_turn), "End turn is in the scroll column")
	assert_true(scroll.is_ancestor_of(hud._order_list), "the turn order is in the scroll column")
	var visible := get_viewport().get_visible_rect()
	assert_almost_eq(scroll.get_global_rect().end.x, visible.end.x - SandboxHud.MARGIN, 1.0)


func test_turn_panel_ends_at_its_content() -> void:
	await wait_process_frames(2)
	var scroll := _hud()._right_scroll
	var content_bottom := (scroll.get_child(0) as Control).get_global_rect().end.y
	assert_lt(content_bottom + 40.0, get_viewport().get_visible_rect().end.y, "room below the panel")
	assert_almost_eq(scroll.get_global_rect().end.y, content_bottom, 1.0, "the scroll area ends at its content")


## A long turn order or many abilities: the column stops above the bottom edge and scrolls, and End turn
## (at the bottom of the panel) can be scrolled into view.
func test_a_turn_panel_taller_than_the_viewport_scrolls_within_it() -> void:
	var hud := _hud()
	var scroll := hud._right_scroll
	var content := scroll.get_child(0) as Control
	content.custom_minimum_size = Vector2(0, 3000)
	await wait_process_frames(2)
	var visible := get_viewport().get_visible_rect()
	assert_almost_eq(scroll.get_global_rect().end.y, visible.end.y - SandboxHud.MARGIN, 1.0,
			"the column stops a margin above the bottom")
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "the content scrolls")
	scroll.ensure_control_visible(hud._end_turn)
	await wait_process_frames(2)
	var inside := scroll.get_global_rect().grow(1.0).encloses(hud._end_turn.get_global_rect())
	assert_true(inside, "End turn is inside the scrolled area: %s in %s" % [
		hud._end_turn.get_global_rect(), scroll.get_global_rect()])
	content.custom_minimum_size = Vector2.ZERO
	await wait_process_frames(2)
	assert_almost_eq(scroll.get_global_rect().end.y, content.get_global_rect().end.y, 1.0, "shrinks back to the content")
