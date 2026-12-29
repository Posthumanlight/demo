class_name MatchScreen
extends WorldScreen
## Composition root of a match on the adventure map (docs/ui/match-screen.md): builds the match for a map and wires the sim, the
## views, the HUD, the turn of one player (HeroController) and the change between players (HotSeat). No game logic lives here.

const PREVIEW_SCENE := "res://client/adventure/map_preview.tscn"
const PALETTE := preload("res://client/adventure/match/player_palette.tres")
## Camera distance at the start of a turn.
const TURN_DISTANCE := 26.0

## The live match and the services that run it (read-only for anything outside the sim).
var adventure: AdventureMatch
var services: AdventureServices
## Every window; tests put their own here before the screen enters the tree.
var screens: InteractionScreens
## Goes back to the map preview; tests put their own here.
var leave: Callable = func() -> void: get_tree().change_scene_to_file(PREVIEW_SCENE)

var _match_seed := 0

@onready var hot_seat: HotSeat = $HotSeat
@onready var _heroes: HeroesView = $Heroes
@onready var _route: RouteView = $Route
@onready var _flags: OwnerFlagsView = $Flags
@onready var _hud: MatchHud = $Hud
@onready var _controller: HeroController = $Controller


## Call it before the screen enters the tree. The map must have a start position (StartPlaces.regions). `match_seed`: another one
## for every match (AdventureMatchFactory.new_state).
func setup(match_map: AdventureMapDef, rules: AdventureRules, match_seed := 0) -> void:
	map = match_map
	_rules = rules
	_match_seed = match_seed


func _ready() -> void:
	super()
	services = AdventureServices.create_default()
	var state: AdventureState = AdventureMatchFactory.new_state(map, _rules, _match_seed).value
	adventure = AdventureMatch.new(state)
	services.engine.start(adventure)
	if screens == null:
		screens = InteractionScreens.load_default()
	var visuals := HeroVisualCatalog.load_default()
	var stage := MatchStage.new(_world, _heroes, _flags, PALETTE, visuals)
	_hud.unit_visuals = _world.unit_visuals
	_world.look_changed.connect(_on_look_changed)
	show_world(map, MapPlaces.of_state(state))
	_controller.setup(services, adventure, stage, _route, _hud, screens, self)
	hot_seat.setup(services.engine, adventure, stage, _hud, _controller, PALETTE, visuals)
	tapped.connect(_on_tapped)
	_heroes.walking.connect(func(hero: int, _from: Vector2i, _to: Vector2i) -> void: follow(_heroes.view(hero)))
	_heroes.walked.connect(func(_hero: int) -> void: follow(null))
	hot_seat.turn_started.connect(_on_turn_started)
	_hud.hero_pressed.connect(_on_hero_pressed)
	_hud.move_pressed.connect(_controller.move)
	_hud.level_pressed.connect(_controller.open_talents)
	_hud.end_turn_pressed.connect(hot_seat.end_turn)
	_hud.vote_toggled.connect(_on_vote_toggled)
	_hud.kingdom_pressed.connect(_controller.open_kingdom)
	_hud.options_pressed.connect(func() -> void: OptionsPanel.open_over(self))
	_hud.leave_pressed.connect(_ask_to_leave)
	hot_seat.next_turn()


## While something moves, a curtain is down or a hero's window is open.
func is_busy() -> bool:
	return hot_seat.is_busy() or _controller.is_busy()


func _on_tapped(cell: Vector2i, at: Vector2) -> void:
	if hot_seat.is_busy():
		hot_seat.skip_news()
	else:
		_controller.tap(cell, at)


func _on_turn_started(player: int, rewound: bool) -> void:
	_controller.begin(player, rewound)
	_look_at_selected()


func _on_hero_pressed(hero_id: int) -> void:
	if _controller.can_act():
		_controller.select(hero_id)
		_look_at_selected()


func _look_at_selected() -> void:
	var hero := services.engine.view_of(adventure, hot_seat.player()).hero(_controller.selected())
	if hero != null:
		_camera_rig.glide_to(BoardCoords.cell_center(hero.cell), TURN_DISTANCE)


func _on_vote_toggled(wants: bool) -> void:
	if _controller.can_act():
		services.engine.submit(adventure, VoteOrder.new(hot_seat.player(), wants))
		_hud.show_votes(adventure, hot_seat.player())


func _on_look_changed(strategic: bool) -> void:
	_heroes.set_strategic(strategic)
	_route.set_strategic(strategic)
	_flags.visible = not strategic


func _ask_to_leave() -> void:
	ModalPanel.ask(self, "Leave the match? It is not saved.", "Leave").confirmed.connect(func() -> void: leave.call())
