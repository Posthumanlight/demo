extends GutTest
## TurnFeed and ActorIcon (docs/design/combat-ui.md §5): the collapsed / expanded strip, the end-of-round tile,
## touch sizes, taps, and the layout between the HUD columns (scrolling instead of overlapping).

var services: BattleServices
var palette := SidePalette.new()
## Stands in for the viewport: the feed is anchored to its parent's rect.
var host: Control
var feed: TurnFeed


func before_each() -> void:
	services = BattleServices.create_default()
	host = Control.new()
	host.size = Vector2(1152, 648)
	add_child_autofree(host)
	feed = TurnFeed.new()
	host.add_child(feed)


## Re-rendered icons are queue_free'd; let them go before GUT counts orphans.
func after_each() -> void:
	await wait_process_frames(1)


## Side 1: units 1 (speed 5, 4 creatures), 2 (speed 3), 3 (speed 2). Side 2: unit 4 (speed 1). Order: 1, 2, 3, 4.
## `extra` (up to 12) adds that many more side-2 units at the end of the round.
func _battle(extra := 0) -> BattleState:
	var builder := BattleBuilder.new().map(["..........", "..........", "..........", ".........."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 5}).count(4) \
		.unit(1, Vector2i(0, 1)).with_stats({StatIds.SPEED: 3}) \
		.unit(1, Vector2i(0, 2)).with_stats({StatIds.SPEED: 2}) \
		.unit(2, Vector2i(9, 0)).with_stats({StatIds.SPEED: 1})
	for i in extra:  # rows 1-3, columns 5-8; speed 1 ties with unit 4, so they act after it (by id)
		builder.unit(2, Vector2i(5 + i % 4, 1 + floori(i / 4.0))).with_stats({StatIds.SPEED: 1})
	var state := builder.build()
	services.engine.start_battle(state)
	return state


func _end_turn(state: BattleState) -> void:
	services.engine.submit(state, EndTurnOrder.new(state.turns.active_id()))


func test_collapsed_shows_current_and_next() -> void:
	feed.show_state(_battle(), palette)
	assert_false(feed.is_expanded())
	assert_eq(feed.shown_actor_ids(), [1, 2] as Array[int])
	assert_false(feed.has_end_tile())


func test_last_actor_shows_end_of_round_tile() -> void:
	var state := _battle()
	for i in 3:
		_end_turn(state)
	assert_eq(state.turns.remaining(), [4] as Array[int], "setup: the last actor of the round")
	feed.show_state(state, palette)
	assert_eq(feed.shown_actor_ids(), [4] as Array[int])
	assert_true(feed.has_end_tile(), "the end tile takes the second place")


func test_expanded_shows_whole_remaining_round() -> void:
	var state := _battle()
	feed.show_state(state, palette)
	feed.set_expanded(true)
	assert_true(feed.is_expanded())
	assert_eq(feed.shown_actor_ids(), [1, 2, 3, 4] as Array[int])
	assert_true(feed.has_end_tile())
	feed.set_expanded(false)
	assert_eq(feed.shown_actor_ids(), [1, 2] as Array[int])


func test_expand_button_toggles() -> void:
	feed.show_state(_battle(), palette)
	var button := feed.expand_button()
	assert_eq(button.text, TurnFeed.EXPAND_TEXT)
	button.pressed.emit()
	assert_true(feed.is_expanded())
	assert_eq(button.text, TurnFeed.COLLAPSE_TEXT)
	button.pressed.emit()
	assert_false(feed.is_expanded())


func test_expanded_survives_refresh() -> void:
	var state := _battle()
	feed.show_state(state, palette)
	feed.set_expanded(true)
	_end_turn(state)
	feed.show_state(state, palette)
	assert_true(feed.is_expanded())
	assert_eq(feed.shown_actor_ids(), [2, 3, 4] as Array[int])
	feed.show_state(_battle(), palette)  # a rebuilt battle
	assert_true(feed.is_expanded())
	assert_eq(feed.shown_actor_ids(), [1, 2, 3, 4] as Array[int])


func test_icons_are_touch_sized() -> void:
	feed.show_state(_battle(), palette)
	feed.set_expanded(true)
	var icons := feed.icons()
	assert_eq(icons.size(), 4)
	for icon: ActorIcon in icons:
		assert_gte(icon.get_combined_minimum_size().y, 52.0)
		assert_gte(icon.get_combined_minimum_size().x, 52.0)
	assert_eq((icons[0] as ActorIcon).custom_minimum_size, Vector2(ActorIcon.BIG_SIZE, ActorIcon.BIG_SIZE),
			"the active actor's icon is big")
	assert_eq((icons[1] as ActorIcon).custom_minimum_size, Vector2(ActorIcon.SIZE, ActorIcon.SIZE))
	assert_gte(feed.expand_button().get_combined_minimum_size().y, 52.0)
	assert_gte(feed.expand_button().get_combined_minimum_size().x, 52.0)


func test_tapping_an_icon_emits_its_actor() -> void:
	feed.show_state(_battle(), palette)
	var seen: Array = []
	feed.actor_tapped.connect(func(id: int) -> void: seen.append(id))
	(feed.icons()[1] as ActorIcon).pressed.emit()
	assert_eq(seen, [2])


func test_no_entries_hides_the_strip() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).build()
	feed.show_state(state, palette)  # not started
	assert_eq(feed.shown_actor_ids().size(), 0)
	assert_false(feed.has_end_tile())
	assert_false(feed.strip().visible)


func test_feed_takes_no_focus_and_its_root_lets_taps_through() -> void:
	feed.show_state(_battle(), palette)
	assert_eq(feed.mouse_filter, Control.MOUSE_FILTER_IGNORE, "taps beside the strip reach the board")
	assert_eq(feed.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_DISABLED)
	for icon: ActorIcon in feed.icons():
		assert_eq(icon.focus_mode, Control.FOCUS_NONE)


## HUD-like insets on a 1152 x 648 host (the 1280 x 720 window's logical size): the strip is bottom-centre, between
## the insets, and only as wide as its content.
func test_collapsed_strip_is_bottom_centre_and_fits_its_content() -> void:
	feed.set_insets(314.0, 274.0, 12.0)
	feed.show_state(_battle(), palette)
	await wait_process_frames(2)
	var strip := feed.strip().get_global_rect()
	assert_gte(strip.position.x, 314.0)
	assert_lte(strip.end.x, 1152.0 - 274.0)
	assert_almost_eq(strip.end.y, 648.0 - 12.0, 1.0, "a margin above the bottom")
	var middle := 314.0 + (1152.0 - 314.0 - 274.0) / 2.0
	assert_almost_eq(strip.get_center().x, middle, 1.0, "centred between the insets")
	assert_lt(strip.size.x, 1152.0 - 314.0 - 274.0, "narrower than the space: no empty area swallows taps")


## Expanded with more icons than fit: the strip stays between the insets and scrolls.
func test_expanded_strip_scrolls_instead_of_overlapping() -> void:
	feed.set_insets(314.0, 274.0, 12.0)
	feed.show_state(_battle(12), palette)
	feed.set_expanded(true)
	await wait_process_frames(3)
	assert_eq(feed.shown_actor_ids().size(), 16)
	var strip := feed.strip().get_global_rect()
	assert_gte(strip.position.x, 314.0 - 0.5)
	assert_lte(strip.end.x, 1152.0 - 274.0 + 0.5)
	var bar := feed.scroll().get_h_scroll_bar()
	assert_gt(bar.max_value, bar.page + 1.0, "the icons scroll horizontally")
	assert_true(feed.expand_button().get_global_rect().intersects(strip), "the expand button stays in the strip")
	for icon: ActorIcon in feed.icons():
		assert_eq(icon.mouse_filter, Control.MOUSE_FILTER_PASS, "a drag over an icon reaches the scroll container")


## A 19.5:9 phone in landscape (2340 x 1080 scaled to the 648 px base height: 1404 x 648).
func test_phone_landscape_strip_stays_between_the_insets() -> void:
	host.size = Vector2(1404, 648)
	feed.set_insets(314.0, 274.0, 12.0)
	feed.show_state(_battle(12), palette)
	feed.set_expanded(true)
	await wait_process_frames(3)
	var strip := feed.strip().get_global_rect()
	assert_gte(strip.position.x, 314.0 - 0.5)
	assert_lte(strip.end.x, 1404.0 - 274.0 + 0.5)


func test_actor_icon_shows_initials_count_and_side_colour() -> void:
	var state := _battle()
	var entries := TurnFeedModel.entries(state)
	var icon := ActorIcon.new()
	add_child_autofree(icon)
	var color := Color(0.85, 0.25, 0.2)
	icon.setup(entries[0], color, true)
	assert_eq(icon.actor_id(), 1)
	assert_eq(icon.text, entries[0].initials)
	assert_eq(icon.badge_text(), "4")
	assert_false(icon.is_commander_badge_shown())
	assert_eq(icon.tooltip_text, entries[0].label)
	var style := icon.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(style.border_color, color)
	assert_gt(style.border_width_left, 0)


func test_commander_icon_has_cmd_badge_and_no_count() -> void:
	var state := BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.SPEED: 1}) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.SPEED: 1}) \
		.commander(1, {CommanderStatIds.SPEED: 20}).build()
	services.engine.start_battle(state)
	var entry := TurnFeedModel.entries(state)[0]
	assert_true(entry.is_commander, "setup: the commander acts first")
	var icon := ActorIcon.new()
	add_child_autofree(icon)
	icon.setup(entry, Color.WHITE, false)
	assert_true(icon.is_commander_badge_shown())
	assert_eq(icon.badge_text(), "")
