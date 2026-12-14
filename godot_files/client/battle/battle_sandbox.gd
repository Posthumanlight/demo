class_name BattleSandbox
extends Node3D
## Composition root of the battle sandbox: loads the scenario, builds the sim and
## the views, and wires them together. No game logic lives here.

const CAMERA_PITCH_DEGREES := 55.0
const CAMERA_MARGIN := 1.15

@export var scenario: BattleScenarioDef = preload("res://data/scenarios/demo_sandbox.tres")
@export var terrain_palette: TerrainPalette
@export var side_palette: SidePalette
## Seed of the battle's random generator (crits). Fixed, so a sandbox session is reproducible.
@export var random_seed := 1

## The live battle (read-only for anything outside the sim; exposed for tests and debugging).
var state: BattleState

@onready var _camera: Camera3D = $Camera3D
@onready var _board: BoardView = $BoardView
@onready var _highlights: HighlightView = $HighlightView
@onready var _units: UnitsView = $UnitsView
@onready var _controller: SandboxController = $SandboxController
@onready var _hud: SandboxHud = $SandboxHud
var _sites: SitesView


func _ready() -> void:
	var rules := RulesData.load_default()
	var result := BattleFactory.from_scenario(scenario, rules, random_seed)
	if not result.is_ok():
		push_error("Battle sandbox: invalid scenario: %s" % [result.errors])
		return
	state = result.value
	var services := BattleServices.create_default(rules)

	var palette := side_palette if side_palette else SidePalette.new()
	_board.build(state.grid, terrain_palette if terrain_palette else TerrainPalette.new())
	_units.build(state, palette)
	_sites = SitesView.new()
	_sites.name = "SitesView"
	add_child(_sites)
	_sites.build(state, palette)
	_frame_camera(state.grid)

	var events := BattleEventPlayer.new()
	_units.register_animations(events)
	_sites.register_animations(events)
	_hud.register_animations(events, state)
	_controller.setup(state, services, events, _highlights, _camera)
	_controller.selection_changed.connect(_hud.show_unit)
	_controller.commander_active.connect(_hud.show_commander)
	_controller.order_rejected.connect(_hud.show_message)
	_controller.attack_previewed.connect(_hud.show_attack_preview)
	_controller.turn_changed.connect(_hud.show_turns)
	_controller.turn_changed.connect(func(current: BattleState) -> void:
		_hud.show_abilities(current.actor(current.turns.active_id()), current, services))
	_controller.ability_aiming.connect(_hud.show_ability_aiming)
	_controller.ability_previewed.connect(func(ability: AbilityDef, preview: AbilityPreview) -> void:
		_hud.show_ability_preview(ability, preview, state))
	_hud.ability_pressed.connect(_controller.select_ability)
	_controller.turn_changed.connect(_hud.show_objectives)
	_controller.battle_ended.connect(func(outcome: BattleOutcome) -> void: _hud.show_outcome(outcome, state))
	_hud.set_side_palette(palette)
	_hud.show_seed(random_seed)
	_hud.show_objectives(state)
	_hud.zoc_toggled.connect(func(on: bool) -> void: _controller.show_zoc = on)
	_hud.deselect_pressed.connect(_controller.deselect)
	_hud.end_turn_pressed.connect(_controller.end_turn)
	_controller.start_battle()


## Fixed angled camera that fits the whole board (a touch camera rig comes later).
func _frame_camera(grid: BattleGrid) -> void:
	var center := BoardCoords.board_center(grid)
	var extent := maxf(grid.width, grid.height * 1.4) * BoardCoords.CELL_SIZE * 0.5
	var distance := extent / tan(deg_to_rad(_camera.fov * 0.5)) * CAMERA_MARGIN
	var pitch := deg_to_rad(CAMERA_PITCH_DEGREES)
	_camera.position = center + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	_camera.look_at(center)
