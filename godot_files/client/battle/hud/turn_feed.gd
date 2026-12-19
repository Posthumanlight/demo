class_name TurnFeed
extends Control
## The turn-order feed (docs/design/combat-ui.md §5): a horizontal strip of actor icons at the bottom centre of the
## screen. Collapsed it shows the active actor (big) and the next one, or an "End of round" tile when the active
## actor is the last of the round; expanded it shows the rest of this round (TurnFeedModel) and the end tile, and
## scrolls horizontally when it does not fit. Tapping an icon emits `actor_tapped`; the composition root reacts.
##
## The feed's own rect spans the space between the HUD columns (`set_insets`) but ignores the mouse: only the strip
## (as wide as its content, centred) takes taps, so the board beside it stays tappable. Takes no focus (the arrow
## keys pan the camera).

signal actor_tapped(actor_id: int)

const EXPAND_TEXT := "▸"
const COLLAPSE_TEXT := "▾"
const BUTTON_SIZE := 52
## Entries shown collapsed: the active actor and the next one.
const COLLAPSED_SHOWN := 2
const SEPARATION := 6
## Height of the feed's (mouse-ignoring) rect; the strip sits at its bottom.
const HEIGHT := 140
const END_TEXT := "End of\nround"
const END_FONT_SIZE := 13
const END_COLOR := Color(0.2, 0.21, 0.24)
const STRIP_COLOR := Color(0.07, 0.08, 0.10, 0.9)

var _strip: PanelContainer
var _scroll: ScrollContainer
var _row: HBoxContainer
var _expand: Button
var _end_tile: Control
## TurnFeedEntry objects of the last show_state (untyped on purpose: a Node script).
var _entries: Array = []
var _palette := SidePalette.new()
var _expanded := false
var _layout_queued := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	set_insets(0.0, 0.0, 0.0)

	_strip = PanelContainer.new()
	_strip.name = "Strip"
	var style := StyleBoxFlat.new()
	style.bg_color = STRIP_COLOR
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	_strip.add_theme_stylebox_override("panel", style)
	_strip.visible = false
	add_child(_strip)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", SEPARATION)
	_strip.add_child(box)
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", SEPARATION)
	_scroll.add_child(_row)
	_expand = Button.new()
	_expand.text = EXPAND_TEXT
	_expand.focus_mode = Control.FOCUS_NONE
	_expand.custom_minimum_size = Vector2(BUTTON_SIZE, BUTTON_SIZE)
	_expand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_expand.add_theme_font_size_override("font_size", 32)
	_expand.pressed.connect(_on_expand_pressed)
	box.add_child(_expand)

	resized.connect(_queue_layout)
	_strip.minimum_size_changed.connect(_queue_layout)


## Keeps the feed `left` px from the left edge and `right` px from the right one (clear of the HUD columns), and its
## strip `bottom` px above the bottom edge.
func set_insets(left: float, right: float, bottom: float) -> void:
	offset_left = left
	offset_right = -right
	offset_bottom = -bottom
	offset_top = -bottom - HEIGHT


## The strip's background (the HUD passes its column style, so they match).
func set_panel_style(style: StyleBox) -> void:
	_strip.add_theme_stylebox_override("panel", style)
	_queue_layout()


## Rebuilds the icons from the state's remaining round, in side colours from `palette`.
func show_state(state: BattleState, palette: SidePalette) -> void:
	_palette = palette
	_entries.clear()
	for entry in TurnFeedModel.entries(state):
		_entries.append(entry)
	_render()


## Expanded = the whole remaining round. Kept across refreshes and rebuilt battles.
func set_expanded(on: bool) -> void:
	_expanded = on
	_render()


func is_expanded() -> bool:
	return _expanded


## Actor ids of the icons shown, in order (an actor with an extra turn appears twice).
func shown_actor_ids() -> Array[int]:
	var out: Array[int] = []
	for icon: ActorIcon in icons():
		out.append(icon.actor_id())
	return out


## The ActorIcons shown, in order.
func icons() -> Array:
	return _row.get_children().filter(func(child: Node) -> bool: return child is ActorIcon)


func has_end_tile() -> bool:
	return _end_tile != null


## The visible strip (the only part of the feed that takes taps).
func strip() -> PanelContainer:
	return _strip


func scroll() -> ScrollContainer:
	return _scroll


func expand_button() -> Button:
	return _expand


func _on_expand_pressed() -> void:
	set_expanded(not _expanded)


func _on_icon_pressed(actor_id: int) -> void:
	actor_tapped.emit(actor_id)


func _render() -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_end_tile = null
	_expand.text = COLLAPSE_TEXT if _expanded else EXPAND_TEXT
	_strip.visible = not _entries.is_empty()
	if _entries.is_empty():
		return
	var shown := _entries.size() if _expanded else mini(COLLAPSED_SHOWN, _entries.size())
	for i in shown:
		var entry: TurnFeedEntry = _entries[i]
		var icon := ActorIcon.new()
		icon.setup(entry, _palette.color_for(entry.side), entry.is_active)
		icon.pressed.connect(_on_icon_pressed.bind(entry.actor_id))
		_row.add_child(icon)
	if _expanded or shown < COLLAPSED_SHOWN:
		_end_tile = _make_end_tile()
		_row.add_child(_end_tile)
	_scroll.scroll_horizontal = 0
	_queue_layout()


func _make_end_tile() -> Control:
	var tile := PanelContainer.new()
	tile.name = "EndTile"
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.custom_minimum_size = Vector2(ActorIcon.SIZE, ActorIcon.SIZE)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = END_COLOR
	style.set_corner_radius_all(ActorIcon.RADIUS)
	tile.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = END_TEXT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", END_FONT_SIZE)
	label.modulate = Color(1, 1, 1, 0.75)
	tile.add_child(label)
	return tile


## Sizes and places the strip once per frame (after the icons' sizes settle).
func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	_layout.call_deferred()


## The strip is as wide as its content, at most the feed's width (then the icons scroll), centred, at the bottom.
func _layout() -> void:
	_layout_queued = false
	var style := _strip.get_theme_stylebox("panel")
	var pad := style.get_minimum_size() if style != null else Vector2.ZERO
	var row := _row.get_combined_minimum_size()
	var button := _expand.get_combined_minimum_size()
	var full := pad.x + row.x + SEPARATION + button.x
	var width := minf(full, maxf(size.x, 0.0))
	var bar := _scroll.get_h_scroll_bar().get_combined_minimum_size().y if full > size.x + 0.5 else 0.0
	var height := pad.y + maxf(row.y + bar, button.y)
	_strip.size = Vector2(width, height)
	# The panel never shrinks below its minimum, so place it by the size it took.
	_strip.position = Vector2((size.x - _strip.size.x) / 2.0, size.y - _strip.size.y)
