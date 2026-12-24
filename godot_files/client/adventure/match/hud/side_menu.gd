class_name SideMenu
extends PanelContainer
## The buttons down the right side of the match HUD: the minimap's place, Kingdom (both placeholders), Menu, and the vote while
## turns go one after another.

signal kingdom_pressed
signal menu_pressed
## True = the player wants simultaneous turns.
signal vote_toggled(wants: bool)

const WIDTH := 132
const MINIMAP_HEIGHT := 88
const MINIMAP_COLOR := Color(0.12, 0.16, 0.14)
const VOTE_FONT_SIZE := 13

var _kingdom: Button
var _vote: Button


func _init() -> void:
	add_theme_stylebox_override("panel", HudColumn.panel_style())
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	add_child(box)
	var minimap := PanelContainer.new()
	minimap.custom_minimum_size.y = MINIMAP_HEIGHT
	minimap.add_theme_stylebox_override("panel", HudColumn.flat_box(MINIMAP_COLOR, 0))
	box.add_child(minimap)
	var later := Label.new()
	later.text = "Minimap"
	later.modulate.a = 0.5
	later.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	later.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	minimap.add_child(later)
	_kingdom = TouchButton.solid(TouchButton.make("Kingdom", func() -> void: kingdom_pressed.emit(), box))
	TouchButton.solid(TouchButton.make("Menu", func() -> void: menu_pressed.emit(), box))
	_vote = TouchButton.solid(TouchButton.make("", func() -> void: vote_toggled.emit(_vote.button_pressed), box))
	_vote.toggle_mode = true
	_vote.add_theme_font_size_override("font_size", VOTE_FONT_SIZE)
	for state: StringName in [&"pressed", &"hover_pressed"]:
		_vote.add_theme_stylebox_override(state, HudColumn.flat_box(TouchButton.ACCENT, TouchButton.PADDING))
	_vote.visible = false


## `voted`: whether this player's vote stands.
func show_vote(votes: int, players: int, voted: bool) -> void:
	_vote.visible = true
	_vote.text = "Play all at once?\n%d of %d votes" % [votes, players]
	_vote.set_pressed_no_signal(voted)


func hide_vote() -> void:
	_vote.visible = false


## Null while there is nothing to vote on.
func vote_button_shown() -> Button:
	return _vote if _vote.visible else null


func set_busy(on: bool) -> void:
	_kingdom.disabled = on
	_vote.disabled = on
