class_name HudColumn
extends ScrollContainer
## A HUD column at the top left or top right: a dark panel in a vertical ScrollContainer (touch drag or wheel), so every
## button stays reachable on a short phone-landscape viewport. The column is only as tall as its content (at most the
## viewport minus the margins), so taps below the panel are not swallowed by an empty scroll area.

## Gap between the columns and the viewport edges.
const MARGIN := 12
## The panel's background: dark and nearly opaque, so text reads over the ground.
const PANEL_COLOR := Color(0.07, 0.08, 0.10, 0.9)
const PANEL_RADIUS := 6
const PANEL_PADDING := 8
## Smallest height of anything one can tap.
const TOUCH_HEIGHT := 52

## The column's only child; put one container into it.
var panel := PanelContainer.new()


## `width` includes the scroll bar.
func _init(on_right: bool, width: int) -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if on_right:
		set_anchors_preset(Control.PRESET_TOP_RIGHT)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		offset_left = -(MARGIN + width)
		offset_right = -MARGIN
	else:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		offset_left = MARGIN
		offset_right = MARGIN + width
	offset_top = MARGIN
	# Touch-first HUD: no keyboard focus anywhere in it, because the arrow keys pan the camera
	# (docs/combat design/camera.md). Recursive, so buttons added later are covered too.
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	panel.add_theme_stylebox_override("panel", panel_style())
	add_child(panel)
	panel.minimum_size_changed.connect(fit)


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


## The one background of HUD panels: dark, nearly opaque, rounded, with a little padding.
static func panel_style() -> StyleBoxFlat:
	return flat_box(PANEL_COLOR, PANEL_PADDING)


## The shape of every box in the UI: one colour, rounded corners.
static func flat_box(color: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(padding)
	return style


## Sizes the column to its content's height, capped at the viewport height minus the top and bottom margins (beyond
## that it scrolls). Runs on viewport resizes and when the content's minimum size changes.
func fit() -> void:
	if not is_inside_tree():
		return
	var available := get_viewport().get_visible_rect().size.y - 2 * MARGIN
	offset_bottom = MARGIN + minf(panel.get_combined_minimum_size().y, maxf(available, 0.0))
