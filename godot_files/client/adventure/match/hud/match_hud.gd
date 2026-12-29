class_name MatchHud
extends CanvasLayer
## The HUD of a match on the adventure map (docs/ui/match-screen.md §3): stock and day along the top, heroes on the left, the
## selected hero at the bottom, map and menu on the right, End turn in the corner under the right thumb. It only shows and asks
## (signals); the match screen does the work. The space between its parts belongs to the map.

signal hero_pressed(hero_id: int)
signal move_pressed
signal level_pressed
signal end_turn_pressed
signal vote_toggled(wants: bool)
signal kingdom_pressed
signal options_pressed
signal leave_pressed

const GAP := 8
const END_TURN_SIZE := Vector2(148, 64)
const CHIP := 14

## Pictures of the units in an army; null = their initials.
var unit_visuals: UnitVisualCatalog

var _resources := ResourceBar.new()
var _day := PanelContainer.new()
var _day_text := Label.new()
var _player_chip := ColorRect.new()
var _heroes := HeroList.new()
var _hero_panel := HeroPanel.new()
var _side := SideMenu.new()
var _end_turn: Button
var _tip := PointerTooltip.new()
## Whose screen it is; 0 = nobody's yet.
var _player := 0


func _init() -> void:
	_day.add_theme_stylebox_override("panel", HudColumn.panel_style())
	var row := HBoxContainer.new()
	_day.add_child(row)
	_player_chip.custom_minimum_size = Vector2(CHIP, CHIP)
	_player_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_player_chip)
	_day_text.add_theme_font_size_override("font_size", ResourceChip.FONT_SIZE)
	row.add_child(_day_text)
	_end_turn = TouchButton.solid(TouchButton.make("End turn", func() -> void: end_turn_pressed.emit()), TouchButton.ACCENT)
	_end_turn.custom_minimum_size = END_TURN_SIZE
	_place(_resources, Control.PRESET_TOP_LEFT, "Resources")
	_place(_day, Control.PRESET_TOP_RIGHT, "Day")
	_place(_heroes, Control.PRESET_TOP_LEFT, "Heroes")
	_place(_side, Control.PRESET_TOP_RIGHT, "Side")
	_place(_hero_panel, Control.PRESET_BOTTOM_LEFT, "Hero")
	_place(_end_turn, Control.PRESET_BOTTOM_RIGHT, "EndTurn")
	_hero_panel.visible = false
	_tip.set_panel_style(HudColumn.panel_style())
	add_child(_tip)
	_heroes.hero_pressed.connect(hero_pressed.emit)
	_hero_panel.move_pressed.connect(move_pressed.emit)
	_hero_panel.level_pressed.connect(level_pressed.emit)
	_side.kingdom_pressed.connect(kingdom_pressed.emit)
	_side.vote_toggled.connect(vote_toggled.emit)
	_side.menu_pressed.connect(_open_menu)
	_resources.resized.connect(_stack)
	_day.resized.connect(_stack)


## Everything about a player's turn. `state`: the map as this player knows it.
func show_player(adventure: AdventureMatch, state: AdventureState, player: int, palette: SidePalette,
		visuals: HeroVisualCatalog) -> void:
	_player = player
	_resources.show_stock(state.player(player), state.rules)
	_player_chip.color = palette.color_for(player)
	_day_text.text = "Player %d   Day %d" % [player, state.day]
	_heroes.show_heroes(state.heroes_of(player), palette.color_for(player), visuals)
	show_votes(adventure, player)


func show_votes(adventure: AdventureMatch, player: int) -> void:
	if adventure.mode == AdventureMatch.Mode.SIMULTANEOUS:
		_side.hide_vote()
		return
	var voters := adventure.voters()
	_side.show_vote(voters.size(), adventure.state.player_ids().size(), voters.has(player))


## The hero at the bottom of the screen; 0 = none.
func show_hero(state: AdventureState, hero_id: int) -> void:
	_heroes.select(hero_id)
	_hero_panel.visible = hero_id != 0
	if hero_id != 0:
		_hero_panel.show_hero(state, state.hero(hero_id), unit_visuals)


## The route that Move walks; null = none.
func show_route(route: HeroRoute) -> void:
	_hero_panel.set_can_move(route != null and route.today_steps > 0)


## While something moves or is shown, only the menu can be used.
func set_busy(on: bool) -> void:
	_end_turn.disabled = on
	_heroes.set_busy(on)
	_hero_panel.set_busy(on)
	_side.set_busy(on)


## A short text beside a point of the screen, until `hide_tip` or the next one.
func tip(text: String, at: Vector2) -> void:
	_tip.show_at(text, at, false)


func hide_tip() -> void:
	_tip.hide_tip()


func tip_text() -> String:
	return _tip.text() if _tip.visible else ""


## The stock counts along while events play.
func register_animations(player: EventPlayer) -> void:
	player.register(ResourceGainedEvent.TYPE, func(event: ResourceGainedEvent) -> void:
		if event.player == _player:
			_resources.add(event.resource, event.amount))
	player.register(ResourcesPaidEvent.TYPE, func(event: ResourcesPaidEvent) -> void:
		if event.player == _player:
			for resource in event.amounts:
				_resources.add(resource, -event.amounts[resource]))
	player.register(IncomePaidEvent.TYPE, func(event: IncomePaidEvent) -> void:
		if event.player == _player:
			for resource in event.amounts:
				_resources.add(resource, event.amounts[resource]))


func shown_amount(resource: StringName) -> int:
	return _resources.shown_amount(resource)


## Null while turns are simultaneous.
func vote_button_shown() -> Button:
	return _side.vote_button_shown()


## Every part on screen now.
func parts() -> Array[Control]:
	var out: Array[Control] = [_resources, _day, _heroes, _side, _hero_panel, _end_turn]
	return out.filter(func(part: Control) -> bool: return part.visible)


func _open_menu() -> void:
	var menu := MatchMenu.open_over(self)
	menu.options_pressed.connect(options_pressed.emit)
	menu.leave_pressed.connect(leave_pressed.emit)


func _place(part: Control, corner: Control.LayoutPreset, part_name: String) -> void:
	part.name = part_name
	# Touch-first, and the arrow keys pan the camera (docs/combat design/camera.md).
	part.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	add_child(part)
	part.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, HudColumn.MARGIN)
	var on_right := corner in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]
	var at_bottom := corner in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]
	part.grow_horizontal = Control.GROW_DIRECTION_BEGIN if on_right else Control.GROW_DIRECTION_END
	part.grow_vertical = Control.GROW_DIRECTION_BEGIN if at_bottom else Control.GROW_DIRECTION_END


## The columns hang under the top bars, however high those are.
func _stack() -> void:
	for pair: Array in [[_heroes, _resources], [_side, _day]]:
		var column: Control = pair[0]
		var height := column.offset_bottom - column.offset_top
		column.offset_top = HudColumn.MARGIN + (pair[1] as Control).size.y + GAP
		column.offset_bottom = column.offset_top + height
