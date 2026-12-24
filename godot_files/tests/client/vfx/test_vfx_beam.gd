extends GutTest
## Beams (docs/design/vfx.md §1, §2): a VfxDef's beam piece appears along the whole way from the source to the
## destination at once, stretched to that length.

const DEFS_ROOT := "res://client/vfx/defs/"
const PIECES_ROOT := "res://client/vfx/pieces/"
const MAX_PARTICLES_PER_DEF := 160

var _host: Node3D


func before_each() -> void:
	_host = Node3D.new()
	add_child_autofree(_host)


func _beams() -> Array:
	return _host.get_children().filter(func(n: Node) -> bool: return n is VfxBeam)


func test_stretch_scales_meshes_and_spreads_emitters_along_the_beam() -> void:
	var beam: VfxBeam = VfxFixtures.beam_scene().instantiate()
	add_child_autofree(beam)
	beam.stretch(6.0)
	var ray := beam.get_node("Ray") as Node3D
	assert_almost_eq(ray.scale.z, 6.0, 0.001, "a mesh one unit long now spans the beam")
	assert_almost_eq(ray.scale.x, 1.0, 0.001, "its thickness stays")
	var embers := beam.get_node("Embers") as CPUParticles3D
	assert_almost_eq(embers.position.z, 3.0, 0.001, "centred on the beam")
	assert_almost_eq(embers.emission_box_extents.z, 3.0, 0.001, "and reaching both ends")


func test_a_shot_lays_its_beam_from_the_muzzle_to_the_destination() -> void:
	var def := VfxFixtures.def(true, false, true)
	def.beam = VfxFixtures.beam_scene()
	def.muzzle_forward = 0.5
	var player := VfxPlayer.new(_host)
	player.play_shot(def, Vector3(1, 1, 0), Vector3(5, 1, 0), Color.WHITE)  # not awaited: the beam is there at once
	var beams := _beams()
	assert_eq(beams.size(), 1)
	if beams.size() != 1:
		return
	var beam := beams[0] as VfxBeam
	assert_almost_eq(beam.position.distance_to(Vector3(1.5, 1, 0)), 0.0, 0.001, "starts at the muzzle")
	assert_almost_eq(beam.basis.z.distance_to(Vector3.RIGHT), 0.0, 0.001, "points at the destination")
	assert_almost_eq((beam.get_node("Ray") as Node3D).scale.z, 3.5, 0.001, "reaches it")
	await wait_seconds(0.3)
	assert_eq(_host.get_child_count(), 0, "every piece freed itself")


func test_an_effect_without_a_beam_lays_none() -> void:
	await VfxPlayer.new(_host).play_shot(VfxFixtures.def(), Vector3.ZERO, Vector3(2, 0, 0), Color.WHITE)
	assert_eq(_beams().size(), 0)


func test_a_beam_scene_that_is_not_a_beam_is_rejected() -> void:
	var def := VfxFixtures.def(false, false, false)
	def.beam = VfxFixtures.piece_scene()
	VfxPlayer.new(_host).play_shot(def, Vector3.ZERO, Vector3(2, 0, 0), Color.WHITE)
	assert_push_error("not a VfxBeam")
	assert_eq(_host.get_child_count(), 0)


## The budget of test_vfx_data.gd with the beam counted in, and every shipped beam's paths lead somewhere.
func test_shipped_beams_are_beams_within_the_budget() -> void:
	var beams := 0
	for path in ContentIndex.files(DEFS_ROOT):
		var def: VfxDef = load(path)
		if def.beam == null:
			continue
		beams += 1
		var total := 0
		for scene: PackedScene in [def.launch, def.travel, def.beam, def.impact]:
			if scene == null:
				continue
			var root := scene.instantiate()
			for particles: CPUParticles3D in root.find_children("*", "CPUParticles3D", true, false):
				total += particles.amount
				assert_eq(particles.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: %s casts no shadow" % [def.id, particles.name])
			if scene == def.beam:
				assert_true(root is VfxBeam, String(def.id))
				for node_path in (root as VfxBeam).stretch_nodes:
					assert_true(root.get_node_or_null(node_path) is Node3D, "%s: %s" % [def.id, node_path])
				for node_path in (root as VfxBeam).spread_emitters:
					var emitter := root.get_node_or_null(node_path) as CPUParticles3D
					assert_true(emitter != null and emitter.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX,
							"%s: %s emits from a box" % [def.id, node_path])
			root.free()
		assert_lte(total, MAX_PARTICLES_PER_DEF, def.id)
	assert_gt(beams, 0, "Pyrolance's beam ships")
