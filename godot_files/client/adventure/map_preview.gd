class_name MapPreview
extends WorldScreen
## Composition root of the adventure-map preview (strategic-map-generation.md §8): generates a map from a template, saves
## and opens map files, shows a map as it looks in the game (WorldMapView), and starts a match on it. No game logic lives here.

const BATTLE_SCENE := "res://client/battle/battle_sandbox.tscn"
const MATCH_SCENE := "res://client/adventure/match/match_screen.tscn"
## How much farther left the framed area reaches because of the controls there, in shares of the map's width.
const CONTROLS_SHARE := 0.16

## Where Save writes and Open looks.
@export var maps_dir := "user://maps"

## Template id -> WorldTemplate.
var templates: Dictionary[StringName, WorldTemplate] = {}

## Leaves for another scene (a node); tests put their own here.
var change_scene: Callable = func(scene: Node) -> void: get_tree().change_scene_to_node(scene)

var _generator: WorldGenerator

@onready var _job: WorldGenJob = $Job
@onready var _hud: MapPreviewHud = $Hud


func _ready() -> void:
	super()
	_generator = WorldGenerator.new(_rules)
	tapped.connect(func(cell: Vector2i, _at: Vector2) -> void:
		_hud.show_info(MapInspector.describe(map, _rules, cell)))
	_hud.generate_requested.connect(generate)
	_hud.look_requested.connect(show_strategic)
	_hud.grid_requested.connect(show_grid)
	_world.look_changed.connect(_hud.show_look)
	_hud.save_requested.connect(save_map)
	_hud.open_requested.connect(open_map)
	_hud.back_requested.connect(func() -> void: get_tree().change_scene_to_file(BATTLE_SCENE))
	_hud.options_requested.connect(func() -> void: OptionsPanel.open_over(self))
	_hud.play_requested.connect(play)
	_job.finished.connect(_on_generated)
	var loaded := WorldTemplateLibrary.load_all(WorldTemplateLibrary.DEFAULT_DIR, _rules)
	if loaded.is_ok():
		templates = loaded.value
		_hud.show_status("Choose a template and a seed, then press Generate.")
	else:
		_hud.show_errors(loaded.errors)
	_hud.set_templates(templates)
	_hud.set_saved(_saved_names())


func is_busy() -> bool:
	return _job.is_busy()


## Ignored while another map is being made.
func generate(template_id: StringName, seed_value: int) -> void:
	if templates.has(template_id) and _job.start(_generator, WorldGenRequest.create(templates[template_id], seed_value)):
		_hud.select_template(template_id)
		_hud.set_map_seed(seed_value)
		_hud.set_busy(true)


## Puts a valid map on screen. Without metrics it is measured.
func show_map(new_map: AdventureMapDef, metrics: WorldMetrics = null) -> void:
	show_world(new_map)
	_hud.set_strategic_allowed(_camera_rig.max_distance() >= WorldLook.ENTER)
	_hud.set_can_save(true)
	_hud.set_can_play(not StartPlaces.regions(map).is_empty())
	_hud.show_info(PackedStringArray())
	_hud.show_status(MapPreviewHud.describe(map, metrics if metrics != null else WorldMeasurer.measure(map, _rules)))


func show_grid(on: bool) -> void:
	_world.show_grid = on
	_hud.show_grid(on)


## A match on the map on screen.
func play() -> void:
	var screen: MatchScreen = (load(MATCH_SCENE) as PackedScene).instantiate()
	screen.setup(map, _rules, randi())
	change_scene.call(screen)


func save_map() -> void:
	var map_name := _name_for_file()
	var result := AdventureMapFile.write(_path(map_name), map)
	if not result.is_ok():
		_hud.show_errors(result.errors)
		return
	_hud.set_saved(_saved_names())
	_hud.select_saved(map_name)
	_hud.show_status("Saved %s (%s)" % [map_name, String.humanize_size(result.value)])


## Shows a saved map, or what is wrong with it; then the current map stays.
func open_map(map_name: String) -> void:
	var result := AdventureMapFile.read(_path(map_name))
	var errors := result.errors
	if result.is_ok():
		errors = AdventureMapValidator.validate(result.value, _rules)
	if errors.is_empty():
		show_map(result.value)
	else:
		_hud.show_errors(errors, "Can't open %s: " % map_name)


func _on_generated(result: SimResult) -> void:
	_hud.set_busy(false)
	if result.is_ok():
		show_map(result.value.map, result.value.metrics)
	else:
		_hud.show_errors(result.errors)


func _framed_area() -> Rect2:
	var area := super()
	return area.grow_side(SIDE_LEFT, area.size.x * CONTROLS_SHARE)


func _path(map_name: String) -> String:
	return maps_dir.path_join("%s.%s" % [map_name, AdventureMapFile.EXTENSION])


## The template and the seed, with a number behind them while another map has that name. An opened map may name any
## template, so the name is made safe.
func _name_for_file() -> String:
	var base := ("%s_%d" % [map.template_id if map.template_id != &"" else &"map", map.seed]).validate_filename()
	var out := base
	var number := 1
	while _holds_another_map(_path(out)):
		number += 1
		out = "%s_%d" % [base, number]
	return out


func _holds_another_map(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var found := AdventureMapFile.read(path)
	return not found.is_ok() or AdventureMapCodec.content_hash(found.value) != AdventureMapCodec.content_hash(map)


## File names without the extension, sorted.
func _saved_names() -> PackedStringArray:
	var out := PackedStringArray()
	if DirAccess.dir_exists_absolute(maps_dir):
		for file in DirAccess.get_files_at(maps_dir):
			if file.get_extension() == AdventureMapFile.EXTENSION:
				out.append(file.get_basename())
	out.sort()
	return out
