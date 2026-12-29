class_name HeroPanel
extends PanelContainer
## The selected hero along the bottom of the match HUD: name, level, movement left today, the button that walks the route shown, and
## its army.

signal move_pressed
## The level is a button: it leads to the hero's talents.
signal level_pressed

const LEVEL_WIDTH := 84
## Instead of the level while there is a talent to choose.
const LEVEL_UP := "Level up!"
const NAME_FONT_SIZE := 18
const BAR_SIZE := Vector2(120, 10)
const BAR_COLOR := Color(0.35, 0.75, 0.35)

var _name := Label.new()
var _level: Button
var _army := ArmyRow.new()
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
	_level = TouchButton.make("", func() -> void: level_pressed.emit(), top)
	_level.custom_minimum_size.x = LEVEL_WIDTH
	var movement := VBoxContainer.new()
	movement.alignment = BoxContainer.ALIGNMENT_CENTER
	movement.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	top.add_child(movement)
	movement.add_child(_moves)
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	_bar.add_theme_stylebox_override("fill", HudColumn.flat_box(BAR_COLOR, 0))
	movement.add_child(_bar)
	_move = TouchButton.solid(TouchButton.make("Move", func() -> void: move_pressed.emit(), top), TouchButton.ACCENT)
	_move.custom_minimum_size.x = 72
	box.add_child(_army)
	_refresh()


## `visuals`: for the pictures of the army; may be null.
func show_hero(state: AdventureState, hero: AdventureHero, visuals: UnitVisualCatalog) -> void:
	_name.text = hero.def.display_name
	var can_learn := not TalentOffers.of(state, hero).is_empty()
	_level.text = LEVEL_UP if can_learn else "Level %d" % hero.level()
	TouchButton.solid(_level, TouchButton.ACCENT if can_learn else TouchButton.PLAIN)
	_army.show_army(hero.army, state.rules, visuals)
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
	_level.disabled = _busy
