class_name PointerTooltip
extends PanelContainer
## A small dark tooltip at a screen point: an attack or ability preview at the cursor (following it) or pinned
## beside a tapped target, or a short rejection ("Out of range"). Never takes taps, clicks or focus, and stays
## inside the viewport. Real combat UI (not in the debug group).

## Offset from the anchor to the tooltip's top-left corner.
const OFFSET := Vector2(16, 16)
const FONT_COLOR := Color(0.95, 0.95, 0.92)

var _label: Label
## Bumped by every show / flash / hide, so a stale flash timer cannot hide a newer tip.
var _generation := 0
var _follow := false
var _anchor := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	z_index = 100
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.focus_mode = Control.FOCUS_NONE
	_label.add_theme_color_override("font_color", FONT_COLOR)
	add_child(_label)


## The panel look (the HUD passes its own column style, so the two match).
func set_panel_style(style: StyleBox) -> void:
	add_theme_stylebox_override("panel", style)


func text() -> String:
	return _label.text


## Shows `text` near `anchor` (screen pixels). With `follow_mouse` it then tracks real mouse motion.
func show_at(text: String, anchor: Vector2, follow_mouse: bool) -> void:
	_generation += 1
	_follow = follow_mouse
	_anchor = anchor
	_label.text = text
	visible = true
	_replace()


## Shows `text` for `seconds`, then hides it. A newer show / flash / hide cancels the timer.
func flash(text: String, anchor: Vector2, seconds := 1.5) -> void:
	show_at(text, anchor, false)
	# A method of this node (not a lambda): freeing the tooltip drops the connection with it.
	get_tree().create_timer(seconds).timeout.connect(_on_flash_timeout.bind(_generation))


func _on_flash_timeout(generation: int) -> void:
	if generation == _generation:
		hide_tip()


func hide_tip() -> void:
	_generation += 1
	_follow = false
	visible = false


func _input(event: InputEvent) -> void:
	if not visible or not _follow or not PointerKind.is_hover(event):
		return
	_anchor = (event as InputEventMouseMotion).position
	_replace()


func _replace() -> void:
	# Size from the content now, so the first placement is already right.
	size = get_combined_minimum_size()
	var viewport := get_viewport_rect().size if is_inside_tree() else Vector2.ZERO
	position = place(size, _anchor, viewport)


## Top-left for a tip of `tip_size` near `anchor`: offset (+16, +16), flipped to the left / above the anchor when it
## would overflow, then clamped inside the viewport (a tip bigger than the viewport sits at the origin).
static func place(tip_size: Vector2, anchor: Vector2, viewport: Vector2) -> Vector2:
	var p := anchor + OFFSET
	if p.x + tip_size.x > viewport.x:
		p.x = anchor.x - OFFSET.x - tip_size.x
	if p.y + tip_size.y > viewport.y:
		p.y = anchor.y - OFFSET.y - tip_size.y
	p.x = maxf(0.0, minf(p.x, viewport.x - tip_size.x))
	p.y = maxf(0.0, minf(p.y, viewport.y - tip_size.y))
	return p
