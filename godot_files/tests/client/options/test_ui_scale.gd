extends GutTest
## The UI size as a factor (docs/ui/display-options.md): Auto, the fixed sizes, and the limit that keeps the battle HUD
## side by side.

const BASE := Vector2(1152, 648)
const DESKTOP := Vector2(1920, 1080)
## A 6.1" phone in landscape.
const PHONE := Vector2(2340, 1080)
const PHONE_DPI := 420


func test_auto_leaves_the_desktop_as_it_was() -> void:
	for window: Vector2 in [Vector2(1152, 648), DESKTOP, Vector2(3840, 2160), Vector2(2560, 1080)]:
		assert_eq(UiScale.factor(UiScale.AUTO, window, BASE, 96, false), 1.0, str(window))


func test_auto_makes_buttons_finger_sized_on_a_phone() -> void:
	var factor := UiScale.factor(UiScale.AUTO, PHONE, BASE, PHONE_DPI, true)
	assert_almost_eq(factor, 1.45, 0.01)
	var button_px := HudColumn.TOUCH_HEIGHT * factor * PHONE.y / BASE.y
	assert_almost_eq(button_px / PHONE_DPI * 25.4, 7.62, 0.01, "48 dp in millimetres")


func test_auto_never_shrinks_the_ui() -> void:
	assert_eq(UiScale.factor(UiScale.AUTO, Vector2(2560, 1600), BASE, 320, true), 1.0, "a 10 inch tablet")
	for unknown: int in [72, 0, -1]:
		assert_eq(UiScale.factor(UiScale.AUTO, PHONE, BASE, unknown, true), 1.0, "dpi %d" % unknown)


func test_auto_stops_at_the_largest_size() -> void:
	assert_eq(UiScale.factor(UiScale.AUTO, PHONE, BASE, 640, true), 1.5)


func test_a_fixed_size_is_the_same_in_every_window_it_fits() -> void:
	for percent: int in [75, 100, 125]:
		for window: Vector2 in [BASE, DESKTOP, PHONE, Vector2(640, 360)]:
			assert_almost_eq(UiScale.factor(percent, window, BASE, 96, false), percent / 100.0, 0.0001)
	assert_almost_eq(UiScale.factor(150, PHONE, BASE, PHONE_DPI, true), 1.5, 0.0001, "a long phone has the room")


func test_a_size_that_does_not_fit_is_limited() -> void:
	var factor := UiScale.factor(150, DESKTOP, BASE, 96, false)
	assert_almost_eq(factor, 1152.0 / UiScale.MIN_CANVAS_WIDTH, 0.0001)
	assert_almost_eq(factor, 1.4, 0.01, "16:9")
	assert_eq(UiScale.limit(DESKTOP, BASE), factor)


## Until the window has a size (minimised) nothing is divided by zero.
func test_a_window_without_a_size_keeps_the_ui_as_designed() -> void:
	assert_eq(UiScale.factor(150, Vector2.ZERO, BASE, 96, false), 1.0)
	assert_eq(UiScale.factor(UiScale.AUTO, Vector2(0, 100), BASE, 420, true), 1.0)


func test_phones_are_not_offered_a_size_too_small_to_tap() -> void:
	assert_eq(UiScale.choices(false), [UiScale.AUTO, 75, 100, 125, 150] as Array[int])
	assert_eq(UiScale.choices(true), [UiScale.AUTO, 100, 125, 150] as Array[int])


## The columns, their margins and the collapsed feed: if one of them grows, the limit has to grow with it.
func test_the_smallest_canvas_holds_the_battle_hud() -> void:
	var feed := HudColumn.PANEL_PADDING * 2 + ActorIcon.BIG_SIZE + ActorIcon.SIZE + TurnFeed.BUTTON_SIZE \
			+ TurnFeed.SEPARATION * 2
	assert_gte(UiScale.MIN_CANVAS_WIDTH, float(SandboxHud.LEFT_WIDTH + SandboxHud.RIGHT_WIDTH + 4 * HudColumn.MARGIN + feed))
	assert_gte(UiScale.MIN_CANVAS_WIDTH, float(MapPreviewHud.LEFT_WIDTH + MapPreviewHud.RIGHT_WIDTH + 4 * HudColumn.MARGIN))
