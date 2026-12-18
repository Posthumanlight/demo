extends SceneTree
## Screenshots of fixed battle-UI states, for checking the combat UI's look (docs/design/combat-ui.md). Windowed:
##   godot --path godot_files -s res://tools/combat_ui_capture.gd -- --states=selection --capture=<dir>
## Opens the battle sandbox, waits for the opening to play, then puts it in each state and saves
## `<dir>/<state>.png`. States: selection (the opening: the active unit selected, its reach shown).

const SANDBOX_SCENE := "res://client/battle/battle_sandbox.tscn"
## Upper bound on waiting for the opening's animations.
const OPENING_TIMEOUT_SECONDS := 15.0
## Frames to let a state settle (camera easing, texture upload) before the shot.
const SETTLE_SECONDS := 0.6

var _sandbox: BattleSandbox


func _initialize() -> void:
	var args := _args()
	if not args.has("capture"):
		printerr("usage: -- --capture=<dir> [--states=selection,...]")
		quit(1)
		return
	var states := String(args.get("states", "selection")).split(",", false)
	for state in states:
		if not _preparers().has(state):
			printerr("unknown state '%s' (have: %s)" % [state, ", ".join(_preparers().keys())])
			quit(1)
			return
	_sandbox = load(SANDBOX_SCENE).instantiate()
	root.add_child(_sandbox)
	_run(String(args["capture"]), states)


func _run(dir: String, states: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait_for_opening()
	for state in states:
		await (_preparers()[state] as Callable).call()
		await create_timer(SETTLE_SECONDS).timeout
		await RenderingServer.frame_post_draw
		var path := dir.path_join("%s.png" % state)
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
	quit()


## State name -> coroutine that puts the sandbox in that state.
func _preparers() -> Dictionary:
	return {
		"selection": _prepare_selection,
	}


## The opening already selects the active unit and shows its reach.
func _prepare_selection() -> void:
	await process_frame


func _wait_for_opening() -> void:
	await process_frame
	await process_frame
	var waited := 0.0
	while _sandbox.is_busy() and waited < OPENING_TIMEOUT_SECONDS:
		await create_timer(0.1).timeout
		waited += 0.1


func _args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "true"
	return result
