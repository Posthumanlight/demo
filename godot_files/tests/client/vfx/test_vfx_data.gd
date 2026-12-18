extends GutTest
## Shipped VFX content: every def is playable, every piece is a VfxPiece that frees itself, and effects fit the
## Compatibility renderer and the Android budget (docs/design/vfx.md §Budget).

const DEFS_ROOT := "res://client/vfx/defs/"
const PIECES_ROOT := "res://client/vfx/pieces/"
const MAX_PARTICLES_PER_PIECE := 64
const MAX_PARTICLES_PER_DEF := 160


func _defs() -> Array[VfxDef]:
	var defs: Array[VfxDef] = []
	for path in ContentIndex.files(DEFS_ROOT):
		defs.append(load(path))
	return defs


func _piece_paths() -> PackedStringArray:
	return ContentIndex.files(PIECES_ROOT, ".tscn")


## Instantiates `scene` for inspection; the caller frees the result.
func _open(scene: PackedScene) -> Node:
	return scene.instantiate()


func _particles(root: Node) -> Array[Node]:
	return root.find_children("*", "CPUParticles3D", true, false)


func _particle_count(scene: PackedScene) -> int:
	if scene == null:
		return 0
	var root := _open(scene)
	var total := 0
	for particles: CPUParticles3D in _particles(root):
		total += particles.amount
	root.free()
	return total


func test_there_are_vfx_defs_and_pieces() -> void:
	assert_gt(_defs().size(), 0)
	assert_gt(_piece_paths().size(), 0)


func test_def_ids_match_their_file_names() -> void:
	for path in ContentIndex.files(DEFS_ROOT):
		assert_eq(String((load(path) as VfxDef).id), path.get_file().get_basename(), path)


func test_every_def_has_a_phase_and_sane_timing() -> void:
	for def in _defs():
		assert_true(def.launch != null or def.travel != null or def.impact != null, def.id)
		assert_gt(def.speed, 0.0, def.id)
		assert_gt(def.min_travel_seconds, 0.0, def.id)
		assert_lte(def.min_travel_seconds, def.max_travel_seconds, def.id)


func test_every_piece_root_is_a_vfx_piece() -> void:
	for path in _piece_paths():
		var root := _open(load(path))
		assert_true(root is VfxPiece, path)
		root.free()


func test_pieces_use_cpu_particles_and_no_lights() -> void:
	for path in _piece_paths():
		var root := _open(load(path))
		assert_eq(root.find_children("*", "GPUParticles3D", true, false).size(), 0, path)
		assert_eq(root.find_children("*", "Light3D", true, false).size(), 0, path)
		root.free()


func test_particle_budget() -> void:
	for path in _piece_paths():
		assert_lte(_particle_count(load(path)), MAX_PARTICLES_PER_PIECE, path)
	for def in _defs():
		var total := _particle_count(def.launch) + _particle_count(def.travel) + _particle_count(def.impact)
		assert_lte(total, MAX_PARTICLES_PER_DEF, def.id)


func test_fade_outlasts_particles() -> void:
	for path in _piece_paths():
		var root := _open(load(path))
		if root is VfxPiece:
			for particles: CPUParticles3D in _particles(root):
				assert_gte((root as VfxPiece).fade_seconds, particles.lifetime, "%s: %s" % [path, particles.name])
		root.free()


func test_node_paths_resolve() -> void:
	for path in _piece_paths():
		var root := _open(load(path))
		if root is VfxPiece:
			var piece := root as VfxPiece
			for node_path in piece.tint_targets + piece.hide_on_stop + piece.fade_on_stop:
				assert_not_null(piece.get_node_or_null(node_path), "%s: %s" % [path, node_path])
			for node_path in piece.fade_on_stop:
				var geometry := piece.get_node_or_null(node_path) as GeometryInstance3D
				assert_true(geometry != null and geometry.material_override is BaseMaterial3D,
						"%s: %s fades its material_override" % [path, node_path])
		root.free()
