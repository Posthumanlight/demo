extends SceneTree
## Screenshots of the adventure-map preview, for checking its look. Windowed:
##   godot --path godot_files -s res://tools/map_preview_capture.gd -- --capture=<dir> [--template=border_duel]
##       [--seed=1] [--states=near,mid] [--window=WxH] [--hud=0] [--ui=<percent>]
## Saves `<dir>/<template>_<state>_<window width>.png` (`--window=1560x720` is a 19.5:9 phone in landscape; `--ui` is the
## UI size, limited to what fits the window as in the game's options, never the player's own choice) and prints
## what each picture costs: draw calls, triangles, and the mean and worst time of FRAMES frames without vsync. Run nothing
## else meanwhile. States:
##   near          the first player's start from the closest zoom
##   mid           the middle of the map from just before the strategic look: the most the 3D look ever shows
##   strategic     the whole map
##   city          the start city and what lies around it
##   mountain, water, forest, dense_forest, ruins, swamp, sand, snow   where there is most of that terrain
##   info          the first resource site tapped: its text in the right panel

const ToolArgs := preload("res://tools/tool_args.gd")
const SCENE := "res://client/adventure/map_preview.tscn"
const TERRAIN_STATES: Array[String] = ["mountain", "water", "forest", "dense_forest", "ruins", "swamp", "sand", "snow"]
const STATES: Array[String] = ["near", "mid", "strategic", "city", "mountain", "water", "forest", "ruins", "info"]
## Time for the camera and the layout to settle.
const SETTLE_SECONDS := 0.4
const SITE_DISTANCE := 26.0
## Half the size of the area searched for the most of a terrain, in tiles.
const AROUND := Vector2i(8, 5)
const FRAMES := 120

var _preview: MapPreview


func _initialize() -> void:
	var args := ToolArgs.parse()
	var states := String(args.get("states", ",".join(STATES))).split(",", false)
	var window := String(args.get("window", "1280x720")).split("x")
	var is_known := Array(states).all(
			func(state: String) -> bool: return STATES.has(state) or TERRAIN_STATES.has(state))
	if not args.has("capture") or not is_known or window.size() != 2:
		printerr("usage: -- --capture=<dir> [--template=<id>] [--seed=<n>] [--states=%s] [--window=WxH] [--hud=0]"
				% ",".join(STATES))
		quit(1)
		return
	_run(args, states, Vector2i(window[0].to_int(), window[1].to_int()))


func _run(args: Dictionary, states: PackedStringArray, window: Vector2i) -> void:
	var template := StringName(args.get("template", "border_duel"))
	DirAccess.make_dir_recursive_absolute(String(args["capture"]))
	DisplayServer.window_set_size(window)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	if args.has("ui"):
		root.content_scale_factor = UiScale.factor(int(args["ui"]), root.size, root.content_scale_size, 0, false)
	_preview = load(SCENE).instantiate()
	root.add_child(_preview)
	await process_frame
	(_preview.get_node("Hud") as CanvasLayer).visible = String(args.get("hud", "1")) != "0"
	_preview.generate(template, String(args.get("seed", "1")).to_int())
	while _preview.is_busy():
		await process_frame
	if _preview.map == null:
		printerr("no map for template '%s'" % template)
		quit(1)
		return
	for state in states:
		if not _prepare(state):
			print("skipped %s: there is none on this map" % state)
			continue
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


## Moves the camera; false when the map has no such place.
func _prepare(state: String) -> bool:
	var map := _preview.map
	var rig := _preview.get_node("CameraRig") as CameraRig
	var start := WorldMeasurer.start_cells(map, AdventureRules.load_default())[0]
	_preview.frame_map()
	if state != "strategic":
		# Near the switch the look depends on where the camera comes from: it comes from close up.
		(_preview.get_node("World") as WorldMapView).set_view_distance(rig.min_distance())
	match state:
		"near":
			_look_at(start, rig.min_distance())
		"mid":
			_look_at(map.size / 2, WorldLook.ENTER - 1.0)
		"city":
			_look_at(start + Vector2i.UP * 2, SITE_DISTANCE)
		"info":
			var sites := map.objects.filter(
					func(item: AdventureObject) -> bool: return item.def_id == &"gold_mine")
			if sites.is_empty():
				return false
			_look_at(sites[0].anchor, SITE_DISTANCE)
			for pressed: bool in [true, false]:
				var tap := InputEventMouseButton.new()
				tap.button_index = MOUSE_BUTTON_LEFT
				tap.pressed = pressed
				tap.position = rig.camera.unproject_position(BoardCoords.cell_center(sites[0].anchor))
				root.push_input(tap, true)
		"strategic":
			pass
		_:
			var place := _most_of(map, StringName(state))
			if place == CellPicker.NO_CELL:
				return false
			_look_at(place, SITE_DISTANCE)
	return true


## The middle of the area with the most tiles of a terrain, away from the map's edge.
static func _most_of(map: AdventureMapDef, terrain: StringName) -> Vector2i:
	var best := CellPicker.NO_CELL
	var most := 0
	for y in range(AROUND.y, map.size.y - AROUND.y, 2):
		for x in range(AROUND.x, map.size.x - AROUND.x, 2):
			var count := 0
			for dy in range(-AROUND.y, AROUND.y + 1):
				for dx in range(-AROUND.x, AROUND.x + 1):
					count += int(map.terrain_id_at(Vector2i(x + dx, y + dy)) == terrain)
			if count > most:
				most = count
				best = Vector2i(x, y)
	return best


func _look_at(cell: Vector2i, distance: float) -> void:
	var rig := _preview.get_node("CameraRig") as CameraRig
	rig.glide_to(BoardCoords.cell_center(cell), distance)
	rig.snap()
