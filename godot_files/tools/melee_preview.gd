extends SceneTree
## Plays a unit's melee attack on another unit in a loop, seen from the side, for tuning the contact
## (docs/art/unit-models.md, Melee contact). Windowed:
##   godot --path godot_files -s res://tools/melee_preview.gd -- --attacker=assassin --target=magi_noviate
##       [--offset=1,1] [--speed=0.25] [--capture=<dir>] [--times=0.2,0.4,...]
## `--offset`: the target's anchor from the attacker's, in cells (default 1,0: next to it). `--speed`: slow motion.
## `--capture=<dir>` plays one attack, saves a PNG at each strike and shortly after the last one, and quits.
## `--times`: with --capture, PNGs at these seconds instead (footwork: does a foot on the ground slide?).
## It is the game's own playback (UnitEventAnimations over a UnitsView); without a model a unit is its block.

const LIGHTING_SCENE := "res://client/battle/lighting/battle_lighting.tscn"
const OPEN_TERRAIN := "res://data/terrain/open.tres"
const MAP_CELLS := 9
const ATTACKER_ID := 1
const TARGET_ID := 2
const PAUSE_SECONDS := 1.0
## The units' idles have started, and the first frames (shader builds) are over.
const SETTLE_SECONDS := 0.5
## Seconds after the last strike of the extra frame: the target is recoiling.
const AFTER_SECONDS := 0.08

var _stage: UnitsView
var _player := EventPlayer.new()


func _initialize() -> void:
	var args := _args()
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var attacker := StringName(args.get("attacker", "assassin"))
	var target := StringName(args.get("target", "magi_noviate"))
	for id: StringName in [attacker, target]:
		if not units.has(id):
			printerr("no unit '%s' (have: %s)" % [id, ", ".join(units.keys())])
			quit(1)
			return
	var offset := String(args.get("offset", "1,0")).split(",")
	if offset.size() != 2 or not offset[0].is_valid_int() or not offset[1].is_valid_int():
		printerr("bad --offset '%s' (want x,y in cells, e.g. 1,1)" % args["offset"])
		quit(1)
		return
	var state := _battle(load(units[attacker]), load(units[target]), Vector2i(int(offset[0]), int(offset[1])))
	if state == null:
		quit(1)
		return
	_build_scene(state)
	Engine.time_scale = float(args.get("speed", "1"))
	if args.has("capture"):
		_capture(String(args["capture"]), "melee_%s_%s_%s" % [attacker, target, "_".join(offset)],
			String(args.get("times", "")).split_floats(",", false))
	else:
		_loop()


func _loop() -> void:
	while true:
		await create_timer(PAUSE_SECONDS).timeout
		await _attack()


## The attack and its damage, as the game plays them.
func _attack() -> void:
	await _player.play([AttackEvent.new(ATTACKER_ID, TARGET_ID, true),
		DamageDealtEvent.new(ATTACKER_ID, TARGET_ID, 12, false, 0)])


func _capture(dir: String, prefix: String, times: PackedFloat64Array) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await create_timer(SETTLE_SECONDS).timeout
	_attack()
	var moments := PackedFloat32Array(Array(times))
	if moments.is_empty():
		moments = _strike_times()
		moments.append(moments[-1] + AFTER_SECONDS)
	var images: Array[Image] = []
	var clock := 0.0
	for moment in moments:
		while clock < moment:
			await process_frame
			clock += root.get_process_delta_time()
		await RenderingServer.frame_post_draw
		images.append(root.get_texture().get_image())
	for i in images.size():  # saved at the end: writing a PNG would stall the attack
		var last := times.is_empty() and i == images.size() - 1
		var path := dir.path_join("%s_%s.png" % [prefix, "after" if last else str(i + 1)])
		images[i].save_png(path)
		print("saved %s (%.3f s)" % [path, moments[i]])
	quit()


## When the attack that has just started lands its strikes.
func _strike_times() -> PackedFloat32Array:
	var attacker := _stage.view(ATTACKER_ID)
	var target := _stage.view(TARGET_ID)
	var visual := _stage.visual_for(ATTACKER_ID)
	var figure := ModelFigure.create(visual) if visual != null else null  # its own: asking restarts the clip
	var apart := attacker.position.distance_to(target.position)
	var timing := FigureTiming.none()
	if figure != null:
		root.add_child(figure)
		var options := figure.melee_options(UnitAction.ATTACK_MELEE)
		timing = figure.play(UnitAction.ATTACK_MELEE, MeleeLunge.choose(options, apart, target.figure().hit_volume()))
		figure.free()
	return MeleeLunge.plan(timing, apart, attacker.figure().hit_volume(),
		attacker.figure().top_height(), target.figure().hit_volume()).strike_times


## The two units on open ground, or null (printed) when they can't stand there.
func _battle(attacker: UnitDef, target: UnitDef, offset: Vector2i) -> BattleState:
	var ground := PackedByteArray()
	ground.resize(MAP_CELLS * MAP_CELLS)
	var at := Vector2i.ONE * (MAP_CELLS / 2)
	var scenario := BattleScenarioDef.create(BattleMapDef.create(MAP_CELLS, MAP_CELLS, [load(OPEN_TERRAIN)], ground),
		[UnitPlacement.create(attacker, 1, at, 10), UnitPlacement.create(target, 3, at + offset, 10)])
	var made := BattleFactory.from_scenario(scenario, RulesData.load_default(), 1)
	if not made.is_ok():
		printerr("\n".join(made.errors))
		return null
	return made.value


func _build_scene(state: BattleState) -> void:
	root.add_child(load(LIGHTING_SCENE).instantiate())  # the battle's own light
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * MAP_CELLS
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.36, 0.26)  # about the battle board's grass
	ground.material_override = material
	ground.position = BoardCoords.board_center(state.grid)
	root.add_child(ground)
	_stage = UnitsView.new()
	root.add_child(_stage)
	_stage.build(state, SidePalette.new(), FigureFactory.new(UnitVisualCatalog.load_default()))
	UnitEventAnimations.register(_player, _stage)
	var from := _stage.view(ATTACKER_ID)
	var to := _stage.view(TARGET_ID)
	from.face(to.position)
	var between := (from.position + to.position) * 0.5
	var apart := from.position.distance_to(to.position)
	var side := (to.position - from.position).normalized().cross(Vector3.UP)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(between + side * (1.2 + apart) + Vector3.UP * 1.15, between + Vector3.UP * 0.7)
	camera.fov = 50.0


func _args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "true"
	return result
