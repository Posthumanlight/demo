class_name BattleSandbox
extends Node3D
## Composition root of the battle sandbox: loads the scenario, builds the sim and
## the views, and wires them together. No game logic lives here.

const MAP_PREVIEW_SCENE := "res://client/adventure/map_preview.tscn"
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"

@export var scenario: BattleScenarioDef = preload("res://data/scenarios/demo_sandbox.tres")
@export var terrain_palette: TerrainPalette
@export var side_palette: SidePalette
@export var ground_style: GroundStyle = preload("res://client/battle/ground/ground_style.tres")
@export var camera_profile: CameraProfile = preload("res://client/camera/profiles/battle_camera.tres")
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
## The battle controller (null during turn 0).
var _controller: SandboxController
## Turn 0's controller (only while a side deploys, docs/design/deployment.md).
var _deployment: DeploymentController
var _palette: SidePalette
## Leaves for another scene (path); tests put their own here.
var change_scene: Callable = func(path: String) -> void: get_tree().change_scene_to_file(path)
## Demo add/remove (SandboxArmyEditor): unit id -> .tres path, the battle's seed, and the random source that picks
## an added unit's anchor (client only; never the battle's own random generator).
var _unit_paths: Dictionary = {}
var _battle_seed := 0
var _army_rng := RandomNumberGenerator.new()
## Zoom and pan (docs/design/camera.md); drives the scene's Camera3D.
var _camera_rig: CameraRig
var _sites: SitesView
var _rules: RulesData
var _services: BattleServices
## Unit figures: models from the shipped unit visuals, blocks for units without one.
var _figures: FigureFactory
## Attack and ability effects on the units stage (shipped ability visuals and defaults).
var _vfx: BattleVfx


func _ready() -> void:
	_rules = RulesData.load_default()
	_services = BattleServices.create_default(_rules)
	_figures = FigureFactory.new(UnitVisualCatalog.load_default())
	_vfx = BattleVfx.create_default(_units)
	_camera_rig = CameraRig.new()
	_camera_rig.name = "CameraRig"
	_camera_rig.profile = camera_profile
	_camera_rig.camera = _camera
	_camera_rig.inputs = CameraInputs.create_default()
	add_child(_camera_rig)
	_controller = $SandboxController as SandboxController
	_hud.zoc_toggled.connect(func(on: bool) -> void:
		if _controller != null:
			_controller.show_zoc = on)
	_hud.zones_toggled.connect(func(on: bool) -> void:
		if _controller != null:
			_controller.show_deploy = on)
	_hud.deselect_pressed.connect(func() -> void:
		if _controller != null:
			_controller.deselect())
	_hud.end_turn_pressed.connect(func() -> void:
		if _controller != null:
			_controller.end_turn())
	_hud.ability_pressed.connect(func(id: StringName) -> void:
		if _controller != null:
			_controller.select_ability(id))
	_hud.deployment_panel.ready_pressed.connect(func() -> void:
		if _deployment != null:
			_deployment.confirm_side())
	_hud.deployment_panel.add_requested.connect(_on_add_requested)
	_hud.deployment_panel.remove_requested.connect(_on_remove_requested)
	_hud.turn_feed.actor_tapped.connect(_on_feed_actor_tapped)
	_load_unit_ids()
	_hud.generate_requested.connect(_on_generate_requested)
	_hud.world_map_requested.connect(_on_world_map_requested)
	_hud.options_requested.connect(func() -> void: OptionsPanel.open_over(self))
	if start_battle(scenario, random_seed):
		_hud.show_provenance("Hand-made map")


## Builds the battle for `scenario` and (re)builds the board, the views, the HUD state and the controller
## from it, tearing down the previous battle's. Returns false (the old battle stays) if the scenario is invalid.
## A battle with deploy zones opens with turn 0 (DeploymentController); the battle controller takes over after
## the last side's Ready.
func start_battle(new_scenario: BattleScenarioDef, battle_seed: int) -> bool:
	var result := BattleFactory.from_scenario(new_scenario, _rules, battle_seed)
	if not result.is_ok():
		push_error("Battle sandbox: invalid scenario: %s" % [result.errors])
		return false
	current_scenario = new_scenario
	state = result.value
	_battle_seed = battle_seed
	_army_rng.seed = battle_seed

	# Tear down: the old controllers (they own the highlights' lifetime), the old sites and the pointer tooltip (freed
	# controllers emit no preview_cleared, and a battle opening in turn 0 has no turn change to hide it).
	_free_controllers()
	_highlights.clear_all()
	_hud.hide_tip()
	if _sites != null:
		remove_child(_sites)
		_sites.queue_free()
	_hud.reset_toggles()

	_palette = side_palette if side_palette else SidePalette.new()
	_board.build(state.grid, terrain_palette if terrain_palette else TerrainPalette.new(),
			ground_style if ground_style else GroundStyle.new())
	_highlights.build(state.grid)
	_units.build(state, _palette, _figures)
	_sites = SitesView.new()
	_sites.name = "SitesView"
	add_child(_sites)
	_sites.build(state, _palette)
	_camera_rig.frame_area(BoardCoords.board_rect(state.grid))

	var events := BattleEventPlayer.new()
	UnitEventAnimations.register(events, _units, _vfx)
	_sites.register_animations(events)
	_hud.register_animations(events, state)
	_hud.set_side_palette(_palette)
	_hud.show_seed(battle_seed)
	_hud.show_objectives(state)
	_hud.show_unit(null)
	_hud.show_turns(state)
	_hud.show_abilities(null, state, _services)
	if state.deployment.is_pending():
		_begin_deployment(events)
	else:
		_begin_battle(events)
	return true


## True while either controller is playing events (a restart or an army edit must wait for them).
func is_busy() -> bool:
	return (_controller != null and _controller.is_busy()) or (_deployment != null and _deployment.is_busy())


func _free_controllers() -> void:
	for controller: Node in [_controller, _deployment]:
		if controller != null:
			remove_child(controller)
			controller.queue_free()
	_controller = null
	_deployment = null


## Turn 0: the deployment controller and panel; the battle controller after the last Ready.
func _begin_deployment(events: BattleEventPlayer) -> void:
	_deployment = DeploymentController.new()
	_deployment.name = "DeploymentController"
	add_child(_deployment)
	_deployment.setup(state, _services, events, _highlights, _camera)
	_camera_rig.gesture_started.connect(_deployment.cancel_tap)
	var hud := _hud
	var palette := _palette
	_deployment.selection_changed.connect(hud.show_unit)
	_deployment.order_rejected.connect(_on_order_rejected)
	var live := state
	_deployment.side_changed.connect(func(side: int) -> void:
		hud.deployment_panel.show_side(side, palette)
		hud.deployment_panel.set_sides(live.deployment.sides()))
	var finished_with := _deployment
	_deployment.finished.connect(func() -> void: _on_deployment_finished(finished_with, events))
	hud.show_deployment(true)
	_deployment.open()


## The last side was Ready: hand the (already started) battle to the battle controller.
func _on_deployment_finished(finished_with: DeploymentController, events: BattleEventPlayer) -> void:
	if finished_with != _deployment:
		return  # a restart replaced it meanwhile
	_hud.show_deployment(false)
	remove_child(_deployment)
	_deployment.queue_free()
	_deployment = null
	_begin_battle(events)


func _begin_battle(events: BattleEventPlayer) -> void:
	_hud.show_deployment(false)
	_controller = SandboxController.new()
	_controller.name = "SandboxController"
	add_child(_controller)
	_controller.deploy_cells = _deploy_cells(current_scenario)
	_controller.setup(state, _services, events, _highlights, _camera)
	# Overlays switched on during turn 0 (no battle controller then) apply from round 1.
	_controller.show_deploy = _hud.zones_shown()
	_controller.show_zoc = _hud.zoc_shown()
	_camera_rig.gesture_started.connect(_controller.cancel_tap)
	var services := _services
	var hud := _hud
	var live := state
	_controller.selection_changed.connect(hud.show_unit)
	_controller.commander_active.connect(hud.show_commander)
	# Previews and rejections: the pointer tooltip (combat UI), with the details in the debug status.
	_controller.order_rejected.connect(_on_order_rejected)
	_controller.attack_previewed.connect(
		func(preview: DamagePreview, attacker: BattleUnit, anchor: Vector2, hovered: bool) -> void:
			hud.show_attack_preview(preview, attacker)
			hud.show_preview_tip(SandboxHud.attack_tip_text(preview, hovered), anchor, hovered))
	_controller.preview_cleared.connect(hud.hide_tip)
	_controller.turn_changed.connect(func(_current: BattleState) -> void: hud.hide_tip())
	_controller.turn_changed.connect(hud.show_turns)
	_controller.turn_changed.connect(func(current: BattleState) -> void:
		hud.show_abilities(current.actor(current.turns.active_id()), current, services))
	_controller.ability_aiming.connect(hud.show_ability_aiming)
	_controller.ability_previewed.connect(
		func(ability: AbilityDef, preview: AbilityPreview, anchor: Vector2, hovered: bool) -> void:
			hud.show_ability_preview(ability, preview, live)
			hud.show_preview_tip(SandboxHud.ability_tip_text(ability, preview, live, hovered), anchor, hovered))
	_controller.turn_changed.connect(hud.show_objectives)
	_controller.battle_ended.connect(func(outcome: BattleOutcome) -> void: hud.show_outcome(outcome, live))
	_controller.start_battle()


## Either controller refused something: the developer message goes to the (debug) status; with a pointer position,
## the player's wording (`tip`, RejectionText) flashes in the tooltip there (docs/design/combat-ui.md §4.4).
func _on_order_rejected(message: String, anchor: Vector2, tip: String) -> void:
	_hud.show_message(message)
	if anchor != SandboxController.NO_ANCHOR:
		_hud.show_rejection_tip(tip, anchor)


## A turn-feed icon was tapped (docs/design/combat-ui.md §5): a unit is inspected (info + selection) and pinged on
## the board; a commander (off the board) only shows its info. The camera stays put. Ignored while events play.
func _on_feed_actor_tapped(actor_id: int) -> void:
	if _controller == null or _controller.is_busy() or state == null:
		return
	var actor := state.actor(actor_id)
	var unit := actor as BattleUnit
	if unit != null:
		_controller.inspect(actor_id)
		_highlights.ping(HighlightGrid.footprint_rect(unit.anchor, unit.size()))
		return
	var commander := actor as BattleCommander
	if commander != null:
		_hud.show_commander(commander)


## Demo: every shipped unit type, for the deployment panel's type picker.
func _load_unit_ids() -> void:
	var found := ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT)
	if not found.is_ok():
		push_error("Battle sandbox: %s" % [found.errors])
		return
	_unit_paths = found.value
	var ids: Array[StringName] = []
	for id: StringName in _unit_paths:
		ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	_hud.deployment_panel.set_unit_ids(ids)


## Demo (turn 0 only): adds a stack of `unit_id` for `side` at a random free spot of its zone and rebuilds the
## battle; turn 0 restarts from the first side, every unit where it stands now.
func _on_add_requested(unit_id: StringName, side: int) -> void:
	if not _can_edit_army():
		return
	var path: String = _unit_paths.get(unit_id, "")
	var def := load(path) as UnitDef if path != "" else null
	if def == null:
		_hud.show_message("No unit type '%s'." % unit_id)
		return
	_rebuild(SandboxArmyEditor.add_unit(current_scenario, state, def, side, _rules, _army_rng))


## Demo (turn 0 only): removes the selected unit and rebuilds the battle.
func _on_remove_requested() -> void:
	if not _can_edit_army():
		return
	var unit_id := _deployment.selected_unit_id()
	if unit_id == DeploymentController.NO_UNIT:
		_hud.show_message("Select a unit to remove.")
		return
	_rebuild(SandboxArmyEditor.remove_unit(current_scenario, state, unit_id))


func _can_edit_army() -> bool:
	if _deployment == null:
		return false
	if is_busy():
		_hud.show_message("Wait for the animations to finish.")
		return false
	return true


func _rebuild(edit: SimResult) -> void:
	if not edit.is_ok():
		_hud.show_message("; ".join(edit.errors))
		return
	var army_rng_state := _army_rng.state
	if start_battle(edit.value, _battle_seed):
		_army_rng.state = army_rng_state  # successive adds keep drawing new spots
		_hud.show_message("")


func _on_world_map_requested() -> void:
	if is_busy():
		_hud.show_message("Wait for the animations to finish, then press World map again.")
		return
	change_scene.call(MAP_PREVIEW_SCENE)


## Generate: the demo's armies on a new random map, as a restart of the battle.
func _on_generate_requested(preset_id: StringName, seed_value: int, size_class: int) -> void:
	if is_busy():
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
