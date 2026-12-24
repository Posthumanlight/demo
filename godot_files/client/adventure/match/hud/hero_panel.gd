class_name HeroPanel
extends PanelContainer
## The selected hero along the bottom of the match HUD: name, movement left today and the button that walks the route shown.
## The level and the army are placeholders.

signal move_pressed

const ARMY_PLACES := 7
const PLACE_SIZE := 44
const PLACE_COLOR := Color(0.16, 0.17, 0.2)
const NAME_FONT_SIZE := 18
const BAR_SIZE := Vector2(120, 10)
const BAR_COLOR := Color(0.35, 0.75, 0.35)

var _name := Label.new()
var _level := Label.new()
var _moves := Label.new()
var _bar := ProgressBar.new()
var _move: Button
var _can_move := false
var _busy := false


func _init() -> void:
	add_theme_stylebox_override("panel", HudColumn.panel_style())
	var box := VBoxContainer.new()
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	_name.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	top.add_child(_name)
	_level.text = "Level 1"
	_level.modulate.a = 0.6
	_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_level)
	var movement := VBoxContainer.new()
	movement.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(movement)
	movement.add_child(_moves)
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	_bar.add_theme_stylebox_override("fill", HudColumn.flat_box(BAR_COLOR, 0))
	movement.add_child(_bar)
	_move = TouchButton.solid(TouchButton.make("Move", func() -> void: move_pressed.emit(), top), TouchButton.ACCENT)
	_move.custom_minimum_size.x = 72
	var army := HBoxContainer.new()
	box.add_child(army)
	for i in ARMY_PLACES:
		var place := Panel.new()
		place.custom_minimum_size = Vector2(PLACE_SIZE, PLACE_SIZE)
		place.add_theme_stylebox_override("panel", HudColumn.flat_box(PLACE_COLOR, 0))
		army.add_child(place)
	_refresh()


func show_hero(hero: AdventureHero) -> void:
	_name.text = hero.def.display_name
	_moves.text = "Move %d / %d" % [hero.moves, hero.max_moves()]
	_bar.max_value = hero.max_moves()
	_bar.value = hero.moves


## Whether there is a route the hero can walk a part of today.
func set_can_move(on: bool) -> void:
	_can_move = on
	_refresh()


func set_busy(on: bool) -> void:
	_busy = on
	_refresh()


func _refresh() -> void:
	_move.disabled = _busy or not _can_move
