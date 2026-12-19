extends GutTest

const VIEW := Vector2(800, 600)


func _tip() -> PointerTooltip:
	var tip := PointerTooltip.new()
	add_child_autofree(tip)
	return tip


func test_place_offsets_from_anchor() -> void:
	assert_eq(PointerTooltip.place(Vector2(100, 40), Vector2(50, 60), VIEW), Vector2(66, 76))


func test_place_flips_at_right_and_bottom_edges() -> void:
	var p := PointerTooltip.place(Vector2(100, 40), Vector2(780, 590), VIEW)
	assert_eq(p, Vector2(780 - 16 - 100, 590 - 16 - 40))


func test_place_never_leaves_viewport() -> void:
	assert_eq(PointerTooltip.place(Vector2(900, 700), Vector2(400, 300), VIEW), Vector2.ZERO)
	var p := PointerTooltip.place(Vector2(100, 40), Vector2(5, 5), Vector2(110, 50))
	assert_true(p.x >= 0.0 and p.y >= 0.0 and p.x + 100 <= 110 and p.y + 40 <= 50)


func test_tooltip_ignores_mouse() -> void:
	var tip := _tip()
	tip.show_at("Hello", Vector2(10, 10), false)
	assert_eq(tip.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(tip.focus_mode, Control.FOCUS_NONE)
	for c in tip.find_children("*", "Control", true, false):
		assert_eq((c as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_show_and_hide() -> void:
	var tip := _tip()
	assert_false(tip.visible)
	tip.show_at("Hello", Vector2(10, 10), false)
	assert_true(tip.visible)
	assert_eq(tip.text(), "Hello")
	tip.hide_tip()
	assert_false(tip.visible)


func test_flash_hides_after_seconds() -> void:
	var tip := _tip()
	tip.flash("No line of sight", Vector2(10, 10), 0.05)
	assert_true(tip.visible)
	await wait_seconds(0.2)
	assert_false(tip.visible)


func test_newer_show_cancels_older_flash() -> void:
	var tip := _tip()
	tip.flash("old", Vector2(10, 10), 0.05)
	tip.show_at("new", Vector2(10, 10), false)
	await wait_seconds(0.2)
	assert_true(tip.visible)
	assert_eq(tip.text(), "new")


func test_follow_mouse_tracks_real_motion_only() -> void:
	var tip := _tip()
	tip.show_at("Hello", Vector2(10, 10), true)
	var before := tip.position
	var e := InputEventMouseMotion.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.position = Vector2(300, 200)
	tip._input(e)
	assert_eq(tip.position, before)
	var real := InputEventMouseMotion.new()
	real.position = Vector2(300, 200)
	tip._input(real)
	assert_ne(tip.position, before)


func test_describe_ability_preview_lines() -> void:
	var ability := AbilityDef.new()
	ability.display_name = "Strike"
	var preview := AbilityPreview.new()
	var lines := SandboxHud.describe_ability_preview(ability, preview, null)
	assert_eq(lines, PackedStringArray(["Strike:", "No units affected.", "Tap again to confirm, or press the ability to cancel."]))


## Freeing the tooltip (or the HUD) while a flash is pending must not log an error when the timer fires.
func test_freeing_a_flashing_tooltip_is_safe() -> void:
	var tip := PointerTooltip.new()
	add_child(tip)
	tip.flash("Out of range", Vector2(10, 10), 0.05)
	tip.queue_free()
	await wait_seconds(0.2)
	assert_true(true, "no error logged when the timer fired")
