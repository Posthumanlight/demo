extends SceneTree
## Renders the units' pictures for armies and lists (UnitVisualDef.portrait) from their models. Windowed:
##   godot --path godot_files -s res://tools/unit_portraits.gd -- [--unit=<id>]
## Saves `assets/ui/portraits/<unit id>.png` for every unit that has a visual of its own (or only the one named). Then run --import
## and set `portrait` in the unit's visual.

const ToolArgs := preload("res://tools/tool_args.gd")
const OUT := "res://assets/ui/portraits/"
const ENVIRONMENT := "res://client/battle/lighting/battle_environment.tres"
## Pixels of the file, and how much larger it is drawn first.
const SIZE := 128
const OVERSAMPLING := 8
## Seen from in front, turned a little and from slightly above, in degrees.
const YAW := 28.0
const PITCH := -10.0
## Room around the figure when it is drawn, in shares of its height.
const ROOM := 1.15
## What is kept: a square of this share of the height, from the top. Head and shoulders of a person; of riders and larger units more.
const BUST := 0.3
const LARGE_BUST := 0.62
## The part of the height, from the top, whose middle is taken for the head's.
const HEAD := 0.12
const MARGIN := 0.03

var _viewport := SubViewport.new()
var _camera := Camera3D.new()


func _initialize() -> void:
	_run(String(ToolArgs.parse().get("unit", "")))


func _run(only: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_build_studio()
	await process_frame
	var rules := RulesData.load_default()
	var visuals := UnitVisualCatalog.load_default()
	var done := 0
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		var type: UnitType = rules.unit_types.get_type(load(path)).value
		if visuals.ids().has(type.id) and (only == "" or only == String(type.id)):
			await _render(type, visuals.visual_for(type.definition), rules.stats)
			done += 1
	if done == 0:
		printerr("no unit '%s' with a visual of its own (have: %s)" % [only, ", ".join(visuals.ids())])
	quit(0 if done > 0 else 1)


func _build_studio() -> void:
	_viewport.size = Vector2i.ONE * SIZE * OVERSAMPLING
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var world := WorldEnvironment.new()
	# The battle's light, but nothing behind the figure.
	world.environment = (load(ENVIRONMENT) as Environment).duplicate()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_energy = 0.8
	_viewport.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	sun.light_energy = 1.6
	_viewport.add_child(sun)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation_degrees = Vector3(PITCH, 0.0, 0.0)
	_viewport.add_child(_camera)


func _render(type: UnitType, visual: UnitVisualDef, stats: StatRegistry) -> void:
	var figure := ModelFigure.create(visual)
	figure.rotation_degrees.y = YAW
	_viewport.add_child(figure)
	figure.freeze()
	var height := figure.top_height()
	_camera.size = height * ROOM
	_camera.position = Vector3(0.0, height * 0.5, 0.0) + _camera.basis.z * 10.0
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	var is_large := type.base_stats[stats.index_of(StatIds.SIZE)] > 1
	image = _square(image, _bust(image, LARGE_BUST if is_large else BUST))
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var path := "%s%s.png" % [OUT, type.id]
	image.save_png(path)
	print("saved ", path)
	figure.free()


## The square below the top of the figure in a picture, with the head in the middle.
static func _bust(image: Image, share: float) -> Rect2i:
	var body := image.get_used_rect()
	var head := Rect2i(body.position, Vector2i(body.size.x, roundi(body.size.y * HEAD)))
	var used := image.get_region(head).get_used_rect()
	var side := roundi(body.size.y * share)
	var middle := body.position.x + used.position.x + used.size.x / 2
	return Rect2i(middle - side / 2, body.position.y, side, side)


## This part of a picture in the middle of a square, with a margin.
static func _square(image: Image, part: Rect2i) -> Image:
	var side := roundi(maxi(part.size.x, part.size.y) * (1.0 + 2.0 * MARGIN))
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.convert(Image.FORMAT_RGBA8)
	var from := part.position - (Vector2i(side, side) - part.size) / 2
	out.blit_rect(image, Rect2i(from, Vector2i(side, side)), Vector2i.ZERO)
	return out
