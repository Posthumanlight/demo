extends GutTest
## VfxPiece: tint, one-shot hold, stop (particles off, hide, fade) and self-free (docs/design/vfx.md).

var _host: Node3D


func before_each() -> void:
	_host = Node3D.new()
	add_child_autofree(_host)


func _spawn(scene: PackedScene) -> VfxPiece:
	var piece: VfxPiece = scene.instantiate()
	_host.add_child(piece)
	return piece


func _albedo(piece: VfxPiece, node_name: String) -> Color:
	return ((piece.get_node(node_name) as GeometryInstance3D).material_override as BaseMaterial3D).albedo_color


func test_stop_turns_particles_off_and_hides_listed_nodes() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.5))
	assert_true((piece.get_node("Sparks") as CPUParticles3D).emitting)
	piece.stop()
	assert_true(piece.is_stopped())
	assert_false((piece.get_node("Sparks") as CPUParticles3D).emitting)
	assert_false((piece.get_node("Core") as Node3D).visible)
	assert_true((piece.get_node("Flash") as Node3D).visible, "faded, not hidden")


## A one-shot emitter still spreading its emission keeps going: turning it off would drop the particles it has
## not emitted yet (the burst would look thinner in the game than in the editor).
func test_stop_leaves_one_shot_emitters_to_finish() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.5))
	var burst := piece.get_node("Burst") as CPUParticles3D
	burst.emitting = true  # mid-emission
	piece.stop()
	assert_true(burst.emitting)
	assert_false((piece.get_node("Sparks") as CPUParticles3D).emitting, "continuous emitters still stop")


func test_stop_fades_listed_nodes() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.3))
	piece.stop()
	await wait_seconds(0.15)
	assert_lt(_albedo(piece, "Flash").a, 0.9)


func test_stop_frees_after_fade() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.02))
	piece.stop()
	await wait_seconds(0.12)
	assert_false(is_instance_valid(piece))


func test_stop_is_idempotent() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.02))
	piece.stop()
	piece.stop()
	await wait_seconds(0.12)
	assert_false(is_instance_valid(piece))


func test_stop_outside_the_tree_frees() -> void:
	var piece: VfxPiece = VfxFixtures.piece_scene().instantiate()
	piece.stop()
	await wait_process_frames(2)
	assert_false(is_instance_valid(piece))


func test_play_once_stops_after_hold() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.05, 0.5))
	piece.play_once()
	assert_false(piece.is_stopped())
	await wait_seconds(0.12)
	assert_true(piece.is_stopped())


func test_play_once_without_hold_stops_at_once() -> void:
	var piece := _spawn(VfxFixtures.piece_scene(0.0, 0.5))
	piece.play_once()
	assert_true(piece.is_stopped())


func test_tint_colours_particles_and_duplicates_materials() -> void:
	var scene := VfxFixtures.piece_scene()
	var tinted := _spawn(scene)
	var plain := _spawn(scene)
	tinted.apply_tint(Color.RED)
	assert_eq((tinted.get_node("Sparks") as CPUParticles3D).color, Color.RED)
	assert_eq(_albedo(tinted, "Core"), Color.RED)
	assert_ne(_albedo(plain, "Core"), Color.RED, "the other instance keeps its material")
