extends GutTest
## DebugUi (the group helpers) and DebugToggle (the button and F3).

var toggle: DebugToggle


func before_each() -> void:
	toggle = DebugToggle.new()
	add_child_autofree(toggle)


func test_toggle_is_pressed_by_default_and_reports_it() -> void:
	assert_true(toggle.is_debug_shown())
	assert_eq(toggle.text, "Debug")
	assert_gte(toggle.custom_minimum_size.y, 52.0)


func test_toggling_emits_the_new_state() -> void:
	var seen: Array = []
	toggle.toggled_debug.connect(func(on: bool) -> void: seen.append(on))
	toggle.button_pressed = false
	toggle.button_pressed = true
	assert_eq(seen, [false, true])


func test_f3_flips_the_toggle() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F3
	event.pressed = true
	toggle._unhandled_input(event)
	assert_false(toggle.is_debug_shown())
	toggle._unhandled_input(event)
	assert_true(toggle.is_debug_shown())


func test_ensure_action_registers_f3_once() -> void:
	DebugUi.ensure_action()
	DebugUi.ensure_action()
	assert_true(InputMap.has_action(DebugUi.ACTION))
	assert_eq(InputMap.action_get_events(DebugUi.ACTION).size(), 1)


func test_set_visible_only_touches_marked_controls() -> void:
	var marked := Label.new()
	var plain := Label.new()
	add_child_autofree(marked)
	add_child_autofree(plain)
	DebugUi.mark(marked)
	DebugUi.set_visible(get_tree(), false)
	assert_false(marked.visible)
	assert_true(plain.visible)
	DebugUi.set_visible(get_tree(), true)
	assert_true(marked.visible)
