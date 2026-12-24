class_name HotSeat
extends Node
## Several players on one device (docs/ui/match-screen.md §5): a curtain, the map as the next player last saw it, what the others
## did since, then its turn. A server will do the same with one player per device.

## A player's turn starts; the map shows what it knows. `rewound`: its last turn didn't count.
signal turn_started(player: int, rewound: bool)

const SKIP_TEXT := "What the others did. Tap to skip."

var _engine: AdventureEngine
var _adventure: AdventureMatch
var _stage: MatchStage
var _hud: MatchHud
var _controller: HeroController
var _palette: SidePalette
var _visuals: HeroVisualCatalog
var _news := EventPlayer.new()

var _player := 0
var _curtain: HandoverPanel
var _showing_news := false
var _skipping := false
## Player -> the map at the start and at the end of its last turn.
var _opened: Dictionary[int, AdventureState] = {}
var _closed: Dictionary[int, AdventureState] = {}


func setup(engine: AdventureEngine, adventure: AdventureMatch, stage: MatchStage, hud: MatchHud, controller: HeroController,
		palette: SidePalette, visuals: HeroVisualCatalog) -> void:
	_engine = engine
	_adventure = adventure
	_stage = stage
	_hud = hud
	_controller = controller
	_palette = palette
	_visuals = visuals
	# No windows here: those are for the player who acts.
	stage.register_animations(_news)
	hud.register_animations(_news)


## Whose turn it is, also while the curtain is still down.
func player() -> int:
	return _player


## Null when the map can be seen.
func curtain() -> HandoverPanel:
	return _curtain if is_instance_valid(_curtain) and not _curtain.is_queued_for_deletion() else null


## Between two turns: a curtain is down or news is shown.
func is_busy() -> bool:
	return _showing_news or curtain() != null


## Hands the screen to the next player.
func next_turn() -> void:
	_player = _engine.open_players(_adventure)[0]
	var news := _engine.take_news(_adventure, _player)
	var known := _known_before(news)
	_hud.set_busy(true)
	if _adventure.state.player_ids().size() > 1:
		_curtain = HandoverPanel.open_over(self, "Player %d · Day %d" % [_player, _adventure.state.day],
				MatchText.news(news, _player, _adventure.state), _palette.color_for(_player))
	_stage.show_state(known)
	_hud.show_player(_adventure, known, _player, _palette, _visuals)
	_hud.show_hero(known, 0)
	if curtain() != null:
		await _curtain.started
	await _show_news(news)
	refresh()
	_opened[_player] = _engine.view_of(_adventure, _player).copy()
	_hud.set_busy(false)
	turn_started.emit(_player, _was_rewound(news))


## The player on screen has finished the day.
func end_turn() -> void:
	if not _controller.can_act():
		return
	_controller.finish()
	_closed[_player] = _engine.view_of(_adventure, _player)
	_engine.submit(_adventure, EndDayOrder.new(_player))
	next_turn()


## The rest of the news is shown at once.
func skip_news() -> void:
	if _showing_news:
		_skipping = true
		_stage.heroes.hurry()


## Shows what the player knows now, exactly.
func refresh() -> void:
	var state := _engine.view_of(_adventure, _player)
	_stage.show_state(state)
	_hud.show_player(_adventure, state, _player, _palette, _visuals)


## What was on the player's screen last: the end of its turn, or its start if that turn was rewound.
func _known_before(news: Array) -> AdventureState:
	return (_opened if _was_rewound(news) else _closed).get(_player, _engine.view_of(_adventure, _player))


static func _was_rewound(news: Array) -> bool:
	return news.any(func(event: AdventureEvent) -> bool: return event is TurnsClashedEvent)


func _show_news(news: Array) -> void:
	_showing_news = true
	_skipping = false
	for event: AdventureEvent in news:
		if _skipping:
			break
		if event is HeroMovedEvent:
			_hud.tip(SKIP_TEXT, Vector2(_hud.get_viewport().get_visible_rect().size.x * 0.5 - 130.0, HudColumn.MARGIN + 40.0))
		await _news.play([event])
	_hud.hide_tip()
	_showing_news = false
