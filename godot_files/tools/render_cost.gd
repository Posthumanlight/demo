extends RefCounted
## What drawing the current picture costs, for the capture tools: draw calls, triangles, and the mean and worst time of FRAMES
## frames. Turn vsync off and run nothing else meanwhile.

const FRAMES := 120


## Vsync and the frame limit would hide the real times.
static func unlock_frame_rate() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0


static func measure(tree: SceneTree) -> String:
	var times := PackedFloat64Array()
	await tree.process_frame
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for time in times:
		sum += time
	return "draw calls %d  triangles %d  frame %.1f ms (median %.1f, worst %.1f)" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			sum / FRAMES, times[FRAMES / 2], times[-1]]
