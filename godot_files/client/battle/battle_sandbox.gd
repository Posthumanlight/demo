class_name BattleSandbox
extends Node3D
## Composition root of the battle sandbox: loads the scenario, builds the sim and
## the views, and wires them together. No game logic lives here.

const CAMERA_PITCH_DEGREES := 55.0
const CAMERA_MARGIN := 1.15
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"

@export var scenario: BattleScenarioDef = preload("res://data/scenarios/demo_sandbox.tres")
@export var terrain_palette: TerrainPalette
@export var side_palette: SidePalette
## Seed of the battle's random generator (crits). Fixed, so a sandbox session is reproducible.
@export var random_seed := 1

## The live battle (read-only for anything outside the sim; exposed for tests and debugging).
var state: BattleState
## The scenario the live battle was built from.
var current_scenario: BattleScenarioDef

@onready var _camera: Camera3D = $Camera3D
@onready var _board: BoardView = $BoardView
@onready var _highlights: HighlightView = $HighlightView
@onready var _units: UnitsView = $UnitsView
@onready var _hud: SandboxHud = $SandboxHud
var _controller: SandboxController
var _sites: SitesView
var _rules: RulesData
var _services: BattleServices
## Unit figures: models from the shipped unit visuals, blocks for units without one.
var _figures: FigureFactory


func _ready() -> void:
	_rules = RulesData.load_default()
	_services = BattleServices.create_default(_rules)
	_figures = FigureFactory.new(UnitVisualCatalog.load_default())
	_controller = $SandboxController as SandboxController
	_hud.zoc_toggled.connect(func(on: bool) -> void: _controller.show_zoc = on)
	_hud.zones_toggled.connect(func(on: bool) -> void: _controller.show_deploy = on)
	_hud.deselect_pressed.connect(func() -> void: _controller.deselect())
	_hud.end_turn_pressed.connect(func() -> void: _controller.end_turn())
	_hud.ability_pressed.connect(func(id: StringName) -> void: _controller.select_ability(id))
	_hud.generate_requested.connect(_on_generate_requested)
	if start_battle(scenario, random_seed):
		_hud.show_provenance("Hand-made map")


## Builds the battle for `scenario` and (re)builds the board, the views, the HUD state and the controller
## from it, tearing down the previous battle's. Returns false (the old battle stays) if the scenario is invalid.
func start_battle(new_scenario: BattleScenarioDef, battle_seed: int) -> bool:
	var result := BattleFactory.from_scenario(new_scenario, _rules, battle_seed)
	if not result.is_ok():
		push_error("Battle sandbox: invalid scenario: %s" % [result.errors])
		return false
	current_scenario = new_scenario
	state = result.value

	# Tear down: the old controller (it owns the highlights' lifetime) and the old sites.
	if _controller != null:
		remove_child(_controller)
		_controller.queue_free()
	_highlights.clear_all()
	if _sites != null:
		remove_child(_sites)
		_sites.queue_free()
	_hud.reset_toggles()

	var palette := side_palette if side_palette else SidePalette.new()
	_board.build(state.grid, terrain_palette if terrain_palette else TerrainPalette.new())
	_units.build(state, palette, _figures)
	_sites = SitesView.new()
	_sites.name = "SitesView"
	add_child(_sites)
	_sites.build(state, palette)
	_frame_camera(state.grid)

	var events := BattleEventPlayer.new()
	UnitEventAnimations.register(events, _units)
	_sites.register_animations(events)
	_hud.register_animations(events, state)
	_controller = SandboxController.new()
	_controller.name = "SandboxController"
	add_child(_controller)
	_controller.deploy_cells = _deploy_cells(new_scenario)
	_controller.setup(state, _services, events, _highlights, _camera)
	var services := _services
	var hud := _hud
	var live := state
	_controller.selection_changed.connect(hud.show_unit)
	_controller.commander_active.connect(hud.show_commander)
	_controller.order_rejected.connect(hud.show_message)
	_controller.attack_previewed.connect(hud.show_attack_preview)
	_controller.turn_changed.connect(hud.show_turns)
	_controller.turn_changed.connect(func(current: BattleState) -> void:
		hud.show_abilities(current.actor(current.turns.active_id()), current, services))
	_controller.ability_aiming.connect(hud.show_ability_aiming)
	_controller.ability_previewed.connect(func(ability: AbilityDef, preview: AbilityPreview) -> void:
		hud.show_ability_preview(ability, preview, live))
	_controller.turn_changed.connect(hud.show_objectives)
	_controller.battle_ended.connect(func(outcome: BattleOutcome) -> void: hud.show_outcome(outcome, live))
	_hud.set_side_palette(palette)
	_hud.show_seed(battle_seed)
	_hud.show_objectives(state)
	_hud.show_unit(null)
	_hud.show_turns(state)
	_hud.show_abilities(null, state, services)
	_controller.start_battle()
	return true


## Generate: the demo's armies on a new random map, as a restart of the battle.
func _on_generate_requested(preset_id: StringName, seed_value: int, size_class: int) -> void:
	if _controller != null and _controller.is_busy():
		_hud.show_message("Wait for the animations to finish, then press Generate again.")
		return
	var preset := load("%s%s.tres" % [SandboxHud.PRESET_DIR, preset_id]) as MapGenPreset
	var biome := load(BIOME_PATH) as MapGenBiome
	if preset == null or biome == null:
		_hud.show_message("Map generation: no preset '%s' or no biome." % preset_id)
		return
	var template := scenario  # the hand-made demo scenario supplies the armies
	var request := GeneratedScenarioBuilder.request_for(template, preset, biome, seed_value, _rules, size_class)
	var errors := request.validate()
	if not errors.is_empty():
		_hud.show_message("Map generation failed: %s" % "; ".join(errors))
		return
	var generated := _services.mapgen.generate(request)
	var built := GeneratedScenarioBuilder.build(template, generated, _rules)
	if not built.is_ok():
		_hud.show_message("Map generation failed: %s" % "; ".join(built.errors))
		return
	if start_battle(built.value, seed_value):
		_hud.show_provenance(SandboxHud.describe_map(
			generated.preset_id, generated.seed, generated.generator_version, generated.used_fallback,
			Vector2i(generated.map.width, generated.map.height)))


## Every cell of every deploy zone, once.
static func _deploy_cells(from: BattleScenarioDef) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	var cells: Array[Vector2i] = []
	for zone in from.deploy_zones:
		for cell in zone.cells:
			if not seen.has(cell):
				seen[cell] = true
				cells.append(cell)
	return cells


## Fixed angled camera that fits the whole board (a touch camera rig comes later).
func _frame_camera(grid: BattleGrid) -> void:
	var center := BoardCoords.board_center(grid)
	var extent := maxf(grid.width, grid.height * 1.4) * BoardCoords.CELL_SIZE * 0.5
	var distance := extent / tan(deg_to_rad(_camera.fov * 0.5)) * CAMERA_MARGIN
	var pitch := deg_to_rad(CAMERA_PITCH_DEGREES)
	_camera.position = center + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	_camera.look_at(center)
