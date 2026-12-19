extends GutTest
## The right HUD column (round, abilities, End turn) scrolls like the left one, so nothing is cropped off a short
## screen, and it is only as tall as its content, so taps below it reach the board. The turn feed
## (docs/design/combat-ui.md §5) sits bottom-centre between the columns; tapping an icon pings that unit and shows
## its info.

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox


func before_each() -> void:
	await _load(null)


## Re-rendered feed icons are queue_free'd; let them go before GUT counts orphans.
func after_each() -> void:
	await wait_process_frames(1)


func _load(scenario: BattleScenarioDef) -> void:
	if sandbox != null:
		remove_child(sandbox)
		sandbox.free()
	sandbox = SCENE.instantiate()
	if scenario != null:
		sandbox.scenario = scenario
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	await _settle()


func _hud() -> SandboxHud:
	return sandbox.get_node("SandboxHud") as SandboxHud


func _controller() -> SandboxController:
	return sandbox.get_node_or_null("SandboxController") as SandboxController


func _settle() -> void:
	for i in 600:
		if not sandbox.is_busy():
			await wait_process_frames(2)
			return
		await wait_process_frames(1)
	fail_test("events never finished playing")


func test_turn_panel_sits_in_a_scroll_column_on_the_right() -> void:
	var hud := _hud()
	var scroll := hud._right_scroll
	assert_not_null(scroll)
	assert_true(scroll.is_ancestor_of(hud._end_turn), "End turn is in the scroll column")
	assert_true(scroll.is_ancestor_of(hud._round), "the round is in the scroll column")
	assert_false(scroll.is_ancestor_of(hud.turn_feed), "the turn feed is not in a column")
	var visible := get_viewport().get_visible_rect()
	assert_almost_eq(scroll.get_global_rect().end.x, visible.end.x - SandboxHud.MARGIN, 1.0)


func test_turn_panel_ends_at_its_content() -> void:
	await wait_process_frames(2)
	var scroll := _hud()._right_scroll
	var content_bottom := (scroll.get_child(0) as Control).get_global_rect().end.y
	assert_lt(content_bottom + 40.0, get_viewport().get_visible_rect().end.y, "room below the panel")
	assert_almost_eq(scroll.get_global_rect().end.y, content_bottom, 1.0, "the scroll area ends at its content")


## A long turn panel or many abilities: the column stops above the bottom edge and scrolls, and End turn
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


## The strip is bottom-centre, between the two columns, even expanded with the whole round (it scrolls instead).
func test_feed_sits_bottom_centre_between_the_columns() -> void:
	var hud := _hud()
	var feed := hud.turn_feed
	assert_true(feed.is_visible_in_tree())
	for expanded in [false, true]:
		feed.set_expanded(expanded)
		await wait_process_frames(3)
		var strip := feed.strip().get_global_rect()
		var visible := get_viewport().get_visible_rect()
		assert_gt(strip.position.x, hud._left_scroll.get_global_rect().end.x, "right of the left column")
		assert_lt(strip.end.x, hud._right_scroll.get_global_rect().position.x, "left of the right column")
		assert_almost_eq(strip.end.y, visible.end.y - SandboxHud.MARGIN, 1.0, "at the bottom")
	assert_eq(feed.shown_actor_ids(), TurnFeedModel.entries(sandbox.state).map(
			func(e: TurnFeedEntry) -> int: return e.actor_id), "expanded: the whole remaining round")


func test_tapping_unit_icon_pings_and_shows_info() -> void:
	var hud := _hud()
	var feed := hud.turn_feed
	feed.set_expanded(true)
	var icon := _icon(feed, func(actor: BattleActor) -> bool:
		return not actor.is_commander() and not sandbox.state.turns.is_active(actor.id))
	assert_not_null(icon, "setup: an inactive unit in the round")
	if icon == null:
		return
	var unit := sandbox.state.unit(icon.actor_id())
	icon.pressed.emit()
	await wait_process_frames(1)
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	var expected := _cells(HighlightGrid.footprint_rect(unit.anchor, unit.size()))
	assert_eq(_sorted(highlights.cells_in(HighlightView.LAYER_PING)), expected, "the unit's cells are pinged")
	assert_string_contains(hud._info.text, "%s  #%d" % [unit.display_name(), unit.id])
	assert_eq(_controller()._selected, unit, "tapping the icon inspects the unit")
	assert_true(sandbox.state.turns.has_started())
	var camera := sandbox.get_node("Camera3D") as Camera3D
	var before := camera.global_transform
	await wait_process_frames(2)
	assert_eq(camera.global_transform, before, "the camera does not move")


func test_tapping_commander_icon_shows_commander_info() -> void:
	var hud := _hud()
	var feed := hud.turn_feed
	feed.set_expanded(true)
	var icon := _icon(feed, func(actor: BattleActor) -> bool: return actor.is_commander())
	assert_not_null(icon, "setup: the demo's commanders are in the round")
	if icon == null:
		return
	var commander := sandbox.state.actor(icon.actor_id()) as BattleCommander
	icon.pressed.emit()
	await wait_process_frames(1)
	assert_string_contains(hud._info.text, "%s  #%d" % [commander.display_name(), commander.id])
	assert_string_contains(hud._info.text, "Tactics Points")
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	assert_eq(highlights.cells_in(HighlightView.LAYER_PING).size(), 0, "commanders are off the board: no ping")


func test_feed_tap_ignored_while_animating() -> void:
	var hud := _hud()
	var feed := hud.turn_feed
	feed.set_expanded(true)
	var icon := _icon(feed, func(actor: BattleActor) -> bool:
		return not actor.is_commander() and not sandbox.state.turns.is_active(actor.id))
	assert_not_null(icon)
	if icon == null:
		return
	var controller := _controller()
	var selected := controller._selected
	controller._mode = SandboxController.Mode.ANIMATING
	icon.pressed.emit()
	var highlights := sandbox.get_node("HighlightView") as HighlightView
	assert_eq(highlights.cells_in(HighlightView.LAYER_PING).size(), 0)
	assert_eq(controller._selected, selected)
	controller._mode = SandboxController.Mode.SELECTED


func test_feed_hidden_during_deployment() -> void:
	var west: Array = []
	var east: Array = []
	for y in 4:
		for x in 3:
			west.append(Vector2i(x, y))
			east.append(Vector2i(x + 5, y))
	await _load(BattleBuilder.new().map(["........", "........", "........", "........"]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}) \
		.unit(2, Vector2i(6, 1)).with_stats({StatIds.SPEED: 9}) \
		.deploy_zone([1], west).deploy_zone([2], east).scenario())
	var hud := _hud()
	assert_false(hud.turn_feed.is_visible_in_tree(), "hidden during turn 0")
	for i in 4:
		if sandbox.get_node_or_null("DeploymentController") == null:
			break
		hud.deployment_panel.ready_pressed.emit()
		await wait_process_frames(2)
		await _settle()
	assert_true(hud.turn_feed.is_visible_in_tree(), "shown from round 1")
	assert_eq(hud.turn_feed.shown_actor_ids(), [2, 1] as Array[int])


func _icon(feed: TurnFeed, accept: Callable) -> ActorIcon:
	for icon: ActorIcon in feed.icons():
		var actor := sandbox.state.actor(icon.actor_id())
		if actor != null and accept.call(actor):
			return icon
	return null


static func _cells(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return _sorted(out)


static func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out
