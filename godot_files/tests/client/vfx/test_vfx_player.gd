extends GutTest
## VfxPlayer: spawns, moves and retires VFX pieces on a host node; a shot returns on arrival (docs/design/vfx.md).

const FROM := Vector3(0.0, 0.5, 0.0)
const TO := Vector3(4.0, 0.5, 0.0)

var _host: Node3D
var _player: VfxPlayer
var _added: Dictionary[String, Node] = {}
var _order: Array[String] = []
## Each piece's transform as it entered the host (one-shot pieces free themselves soon after).
var _spawned_at: Dictionary[String, Transform3D] = {}


func before_each() -> void:
	_added.clear()
	_order.clear()
	_spawned_at.clear()
	_host = Node3D.new()
	add_child_autofree(_host)
	_host.child_entered_tree.connect(_record)
	_player = VfxPlayer.new(_host)


func _record(node: Node) -> void:
	_order.append(String(node.name))
	_added[String(node.name)] = node
	_spawned_at[String(node.name)] = (node as Node3D).transform


func test_shot_spawns_launch_travel_and_impact_in_order() -> void:
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.WHITE)
	assert_eq(_order, ["Launch", "Travel", "Impact"] as Array[String])


func test_shot_returns_at_arrival() -> void:
	var started := Time.get_ticks_msec()
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.WHITE)
	assert_gte(Time.get_ticks_msec() - started, 15, "waited for the travel (min 0.02 s)")
	assert_true(is_instance_valid(_added["Impact"]), "the impact is playing")


func test_travel_piece_ends_at_target_and_fades() -> void:
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.WHITE)
	var travel := _added["Travel"] as VfxPiece
	assert_almost_eq(travel.position.distance_to(TO), 0.0, 0.0001)
	assert_true(travel.is_stopped())


func test_all_pieces_free_themselves() -> void:
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.WHITE)
	await wait_seconds(0.2)
	assert_eq(_host.get_child_count(), 0)


func test_impact_only_def_returns_immediately() -> void:
	var frame := Engine.get_process_frames()
	await _player.play_shot(VfxFixtures.def(false, false, true), FROM, TO, Color.WHITE)
	assert_eq(Engine.get_process_frames(), frame)
	assert_eq(_order, ["Impact"] as Array[String])
	assert_almost_eq((_added["Impact"] as Node3D).position.distance_to(TO), 0.0, 0.0001)


func test_travel_only_def_has_no_impact() -> void:
	await _player.play_shot(VfxFixtures.def(false, true, false), FROM, TO, Color.WHITE)
	assert_eq(_order, ["Travel"] as Array[String])


func test_muzzle_forward_offsets_launch() -> void:
	var def := VfxFixtures.def()
	def.muzzle_forward = 0.5
	await _player.play_shot(def, FROM, TO, Color.WHITE)
	assert_almost_eq(_spawned_at["Launch"].origin.distance_to(Vector3(0.5, 0.5, 0.0)), 0.0, 0.0001)


func test_pieces_face_the_destination_with_their_plus_z() -> void:
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.WHITE)
	var front := _spawned_at["Launch"].basis.z.normalized()
	assert_almost_eq(front.distance_to(Vector3.RIGHT), 0.0, 0.0001)


func test_tint_reaches_the_pieces() -> void:
	await _player.play_shot(VfxFixtures.def(), FROM, TO, Color.RED)
	var core := (_added["Travel"] as Node).get_node("Core") as GeometryInstance3D
	assert_eq((core.material_override as BaseMaterial3D).albedo_color, Color.RED)


func test_play_once_without_scene_is_a_no_op() -> void:
	assert_null(_player.play_once(null, FROM, TO, Color.WHITE))
	assert_eq(_host.get_child_count(), 0)


func test_non_piece_root_is_rejected() -> void:
	var root := Node3D.new()
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	assert_null(_player.spawn(scene, FROM, TO, Color.WHITE))
	assert_push_error("not a VfxPiece")
	assert_eq(_host.get_child_count(), 0)


func test_freeing_the_host_mid_flight_is_safe() -> void:
	var host := Node3D.new()
	add_child(host)
	var player := VfxPlayer.new(host)
	var def := VfxFixtures.def()
	def.min_travel_seconds = 0.2
	def.max_travel_seconds = 0.2
	var finished: Array[bool] = [false]
	var run := func() -> void:
		await player.play_shot(def, FROM, TO, Color.WHITE)
		finished[0] = true
	run.call()
	await wait_seconds(0.05)
	host.free()
	await wait_seconds(0.3)
	assert_true(finished[0], "the shot returns instead of hanging")
