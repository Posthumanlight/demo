extends GutTest
## HudColumn follows the UI size (docs/ui/display-options.md): Window.content_scale_factor changes how many canvas units
## the screen has, and the column must refit by itself.

const TALL := 5000.0

var column: HudColumn


func before_each() -> void:
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	column = HudColumn.new(false, 290)
	var content := Control.new()
	content.custom_minimum_size = Vector2(100, TALL)
	column.panel.add_child(content)
	layer.add_child(column)
	await wait_process_frames(2)


func after_each() -> void:
	get_window().content_scale_factor = 1.0
	await wait_process_frames(1)


func test_changing_the_ui_size_reports_a_new_viewport_size() -> void:
	var before := get_viewport().get_visible_rect().size
	watch_signals(get_viewport())
	get_window().content_scale_factor = 1.25
	assert_signal_emitted(get_viewport(), "size_changed")
	assert_almost_eq(get_viewport().get_visible_rect().size, before / 1.25, Vector2.ONE)


func test_a_column_refits_when_the_ui_size_changes() -> void:
	for factor: float in [1.4, 0.75]:
		get_window().content_scale_factor = factor
		await wait_process_frames(2)
		var visible := get_viewport().get_visible_rect()
		assert_almost_eq(column.get_global_rect().end.y, visible.end.y - HudColumn.MARGIN, 1.0, "at %s" % factor)
