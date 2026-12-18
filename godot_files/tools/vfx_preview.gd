extends SceneTree
## Plays a VFX def in a loop between two markers, for tuning its look (docs/design/vfx.md). Windowed:
##   godot --path godot_files -s res://tools/vfx_preview.gd -- --vfx=fireball [--distance=4] [--tint=ff73d9]
## `--capture=<dir>` plays one shot, saves a few frames there as PNGs and quits.

const DEFS_ROOT := "res://client/vfx/defs/"
const HEIGHT := 0.8
const PAUSE_SECONDS := 1.0
## Seconds after the shot starts at which --capture saves a frame.
const CAPTURE_TIMES: Array[float] = [0.08, 0.2, 0.35, 0.55, 0.75]

var _player: VfxPlayer
var _def: VfxDef
var _from: Vector3
var _to: Vector3
var _tint := Color(1.0, 0.9, 0.4)


func _initialize() -> void:
	var args := _args()
	var id := StringName(args.get("vfx", "fireball"))
	var paths: Dictionary = ContentIndex.paths_by_stem(DEFS_ROOT).value
	if not paths.has(id):
		printerr("no VFX def '%s' (have: %s)" % [id, ", ".join(paths.keys())])
		quit(1)
		return
	_def = load(paths[id])
	if args.has("tint"):
		_tint = Color(args["tint"])
	var distance := float(args.get("distance", "4"))
	_from = Vector3(0.0, HEIGHT, 0.0)
	_to = Vector3(distance, HEIGHT, 0.0)
	var stage := _build_scene(distance)
	_player = VfxPlayer.new(stage)
	if args.has("capture"):
		_capture(String(args["capture"]), id)
	else:
		_loop()


func _loop() -> void:
	while true:
		await _player.play_shot(_def, _from, _to, _tint)
		await create_timer(PAUSE_SECONDS).timeout


func _capture(dir: String, id: StringName) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	_player.play_shot(_def, _from, _to, _tint)
	var elapsed := 0.0
	for i in CAPTURE_TIMES.size():
		await create_timer(CAPTURE_TIMES[i] - elapsed).timeout
		elapsed = CAPTURE_TIMES[i]
		await RenderingServer.frame_post_draw
		var path := dir.path_join("vfx_%s_%d.png" % [id, i])
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
	quit()


func _build_scene(distance: float) -> Node3D:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.08, 0.09, 0.11)
	environment.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(distance + 4.0, 4.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.3, 0.36, 0.26)  # about the battle board's grass
	ground.material_override = ground_material
	ground.position = Vector3(distance * 0.5, 0.0, 0.0)
	root.add_child(ground)
	for x in [0.0, distance]:
		var marker := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.15
		cylinder.bottom_radius = 0.15
		cylinder.height = HEIGHT
		marker.mesh = cylinder
		marker.position = Vector3(x, HEIGHT * 0.5, 0.0)
		root.add_child(marker)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(distance * 0.5, 1.5, 2.8), Vector3(distance * 0.5, HEIGHT * 0.6, 0.0))
	var stage := Node3D.new()
	stage.name = "Stage"
	root.add_child(stage)
	return stage


func _args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "true"
	return result
