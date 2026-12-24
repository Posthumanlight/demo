class_name ActorIcon
extends Button
## One turn-feed icon (docs/design/combat-ui.md §5): a placeholder portrait until units have art. A dark square with
## a side-colour frame and the actor's initials; a count badge (bottom right) for a unit, a "Cmd" badge (top left)
## for a commander. 64 px, 80 px for the active actor. Takes no focus; lets drags through to the feed's scroll.

const SIZE := 64
const BIG_SIZE := 80
const BORDER := 3
const BIG_BORDER := 5
const RADIUS := 6
const BG_COLOR := Color(0.13, 0.14, 0.17)
const FONT_SIZE := 22
const BIG_FONT_SIZE := 28
const BADGE_FONT_SIZE := 13
const BADGE_COLOR := Color(0.03, 0.03, 0.05, 0.85)
const COMMANDER_BADGE := "Cmd"

var _actor_id := -1
var _badge: Label
var _commander_badge: Label


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	# PASS, not STOP: a drag that starts on an icon still scrolls the feed (the press stays handled by the GUI).
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Shows `entry` framed in `color` (its side's), big for the active actor.
func setup(entry: TurnFeedEntry, color: Color, big: bool) -> void:
	_actor_id = entry.actor_id
	var side := BIG_SIZE if big else SIZE
	custom_minimum_size = Vector2(side, side)
	text = entry.initials
	tooltip_text = entry.label
	add_theme_font_size_override("font_size", BIG_FONT_SIZE if big else FONT_SIZE)
	var border := BIG_BORDER if big else BORDER
	add_theme_stylebox_override("normal", frame_style(BG_COLOR, color, border))
	add_theme_stylebox_override("hover", frame_style(BG_COLOR.lightened(0.15), color.lightened(0.2), border))
	add_theme_stylebox_override("pressed", frame_style(BG_COLOR.darkened(0.3), color, border))
	add_theme_stylebox_override("hover_pressed", frame_style(BG_COLOR.darkened(0.3), color, border))
	add_theme_stylebox_override("disabled", frame_style(BG_COLOR, color.darkened(0.4), border))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for label: Label in [_badge, _commander_badge]:
		if label != null:
			remove_child(label)
			label.queue_free()
	_badge = null
	_commander_badge = null
	if entry.is_commander:
		_commander_badge = _add_badge(COMMANDER_BADGE, Control.PRESET_TOP_LEFT, color.darkened(0.35))
	else:
		_badge = _add_badge(str(entry.count), Control.PRESET_BOTTOM_RIGHT, BADGE_COLOR)


func actor_id() -> int:
	return _actor_id


## The count badge's text ("" for a commander).
func badge_text() -> String:
	return _badge.text if _badge != null else ""


func is_commander_badge_shown() -> bool:
	return _commander_badge != null


## A dark square with a coloured frame: how every portrait in the game is framed.
static func frame_style(bg: Color, border_color: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border_color
	style.set_border_width_all(width)
	style.set_corner_radius_all(RADIUS)
	return style


func _add_badge(value: String, corner: Control.LayoutPreset, bg: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", BADGE_FONT_SIZE)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(3)
	style.content_margin_left = 3
	style.content_margin_right = 3
	label.add_theme_stylebox_override("normal", style)
	add_child(label)
	label.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 2)
	# Grow into the icon (if the text's size is only known once in the tree, it still stays in its corner).
	if corner == Control.PRESET_BOTTOM_RIGHT:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return label
