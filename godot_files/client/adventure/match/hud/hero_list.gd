class_name HeroList
extends PanelContainer
## The player's heroes down the left side of the match HUD: a portrait each, or the initial until there is one. A player can
## never have more than three (docs/strategic design/heroes.md §1); the free places are shown empty.

signal hero_pressed(hero_id: int)

const PLACES := 3
const BORDER := 3
const CHOSEN_BORDER := 5
const CHOSEN_COLOR := Color(1.0, 0.95, 0.6)
const FREE_COLOR := Color(0.3, 0.32, 0.36)
const FONT_SIZE := 24

var _list := VBoxContainer.new()
var _color := Color.WHITE
var _busy := false
## Hero id -> its button.
var _buttons: Dictionary[int, Button] = {}


func _init() -> void:
	add_theme_stylebox_override("panel", HudColumn.panel_style())
	add_child(_list)


func show_heroes(heroes: Array[AdventureHero], color: Color, visuals: HeroVisualCatalog) -> void:
	NodeChildren.clear(_list)
	_buttons.clear()
	_color = color
	for hero in heroes:
		var visual := visuals.visual_for(hero.def.id)
		var portrait := visual.portrait if visual != null else null
		var button := _place("" if portrait != null else hero.def.display_name.left(1), hero_pressed.emit.bind(hero.id))
		button.icon = portrait
		button.disabled = _busy
		button.expand_icon = true
		_buttons[hero.id] = button
	for i in range(heroes.size(), PLACES):
		var free := _place("+", func() -> void: pass)
		free.disabled = true
		_frame(free, FREE_COLOR, BORDER)
	select(0)


## 0 = none.
func select(hero_id: int) -> void:
	for id in _buttons:
		_frame(_buttons[id], CHOSEN_COLOR if id == hero_id else _color, CHOSEN_BORDER if id == hero_id else BORDER)


func set_busy(on: bool) -> void:
	_busy = on
	for id in _buttons:
		_buttons[id].disabled = on


func _place(text: String, pressed: Callable) -> Button:
	var button := TouchButton.make(text, pressed, _list)
	button.custom_minimum_size = Vector2(ActorIcon.SIZE, ActorIcon.SIZE)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button


static func _frame(button: Button, color: Color, border: int) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, ActorIcon.frame_style(ActorIcon.BG_COLOR, color, border))
