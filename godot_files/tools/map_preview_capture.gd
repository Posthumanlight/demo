extends SceneTree
## Screenshots of the adventure-map preview, for checking its look. Windowed:
##   godot --path godot_files -s res://tools/map_preview_capture.gd -- --capture=<dir> [--template=border_duel]
##       [--seed=1] [--states=tiles,global] [--window=WxH]
## Saves `<dir>/<template>_<state>_<window width>.png` (`--window=1560x720` is a 19.5:9 phone in landscape) and prints
## what each picture costs: draw calls, triangles, and the mean and worst time of FRAMES frames without vsync. Run nothing
## else meanwhile. States:
##   tiles         the whole map as tiles
##   tiles_zoomed  close to the first player's city
##   global        the whole map as regions, nodes and links
##   info          the first resource site tapped: its text in the right panel

const ToolArgs := preload("res://tools/tool_args.gd")
const SCENE := "res://client/adventure/map_preview.tscn"
const STATES: Array[String] = ["tiles", "tiles_zoomed", "global", "info"]
## Time for the camera and the layout to settle.
const SETTLE_SECONDS := 0.4
const CLOSE_ZOOM := 0.25
const FRAMES := 120

var _preview: MapPreview


func _initialize() -> void:
	var args := ToolArgs.parse()
	var states := String(args.get("states", ",".join(STATES))).split(",", false)
	var window := String(args.get("window", "1280x720")).split("x")
	var is_known := Array(states).all(func(state: String) -> bool: return STATES.has(state))
	if not args.has("capture") or not is_known or window.size() != 2:
		printerr("usage: -- --capture=<dir> [--template=<id>] [--seed=<n>] [--states=%s] [--window=WxH]" % ",".join(STATES))
		quit(1)
		return
	_run(args, states, Vector2i(window[0].to_int(), window[1].to_int()))


func _run(args: Dictionary, states: PackedStringArray, window: Vector2i) -> void:
	var template := StringName(args.get("template", "border_duel"))
	DirAccess.make_dir_recursive_absolute(String(args["capture"]))
	DisplayServer.window_set_size(window)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_preview = load(SCENE).instantiate()
	root.add_child(_preview)
	await process_frame
	_preview.generate(template, String(args.get("seed", "1")).to_int())
	while _preview.is_busy():
		await process_frame
	if _preview.map == null:
		printerr("no map for template '%s'" % template)
		quit(1)
		return
	for state in states:
		_prepare(state)
		await create_timer(SETTLE_SECONDS).timeout
		await RenderingServer.frame_post_draw
		var path := String(args["capture"]).path_join("%s_%s_%d.png" % [template, state, window.x])
		root.get_texture().get_image().save_png(path)
		print("saved %s  %s" % [path, await _cost()])
	quit()


## What drawing the current picture costs.
func _cost() -> String:
	var times := PackedFloat64Array()
	await process_frame
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for time in times:
		sum += time
	return "draw calls %d  triangles %d  frame %.1f ms (worst %.1f)" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			sum / FRAMES, times[-1]]


func _prepare(state: String) -> void:
	var map := _preview.map
	var rig := _preview.get_node("CameraRig") as CameraRig
	_preview.frame_map()
	_preview.set_mode(MapPreview.Mode.GLOBAL if state == "global" else MapPreview.Mode.TILES)
	var site: AdventureObject = map.objects.filter(
			func(item: AdventureObject) -> bool: return item.def_id == &"gold_mine")[0]
	match state:
		"tiles_zoomed":
			_look_at(rig, map.object(map.territories[0].node_id).anchor)
		"info":
			_look_at(rig, site.anchor)
			for pressed: bool in [true, false]:
				var tap := InputEventMouseButton.new()
				tap.button_index = MOUSE_BUTTON_LEFT
				tap.pressed = pressed
				tap.position = rig.camera.unproject_position(BoardCoords.cell_center(site.anchor))
				root.push_input(tap, true)


func _look_at(rig: CameraRig, cell: Vector2i) -> void:
	rig.target.zoom = CLOSE_ZOOM
	rig.target.focus = BoardCoords.cell_center(cell)
	rig.snap()
