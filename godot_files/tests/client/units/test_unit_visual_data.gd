extends GutTest
## Shipped unit models and visuals: the import pipeline ran on every model, the models fit the Android budget,
## and every visual's clips exist (docs/art/unit-models.md).

const MODELS_ROOT := "res://assets/units/"
const IMPORT_SCRIPT := "res://tools/import/meshy_unit_import.gd"
## Triangle budget per unit model, times footprint size squared.
const TRIANGLES_PER_CELL := 6000
const MAX_TEXTURE_SIZE := 1024
## Units that ship with a 3D model (docs/art/unit-models.md).
const MODELLED_UNITS: Array[StringName] = [&"magi_noviate", &"assassin"]


func _models() -> PackedStringArray:
	return ContentIndex.files(MODELS_ROOT, ".glb")


## Footprint size of the unit whose visual uses `model_path` (1 for a model no visual uses yet).
func _size_for(model_path: String, rules: RulesData) -> int:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	for path in ContentIndex.files(UnitVisualCatalog.VISUALS_ROOT):
		var visual: UnitVisualDef = load(path)
		if visual.scene != null and visual.scene.resource_path == model_path and units.has(visual.unit_id):
			return (rules.unit_types.get_type(load(units[visual.unit_id])).value as UnitType).size
	return 1


func test_there_are_unit_models() -> void:
	assert_gt(_models().size(), 0)


func test_every_model_uses_the_unit_import_pipeline() -> void:
	for path in _models():
		var config := ConfigFile.new()
		assert_eq(config.load(path + ".import"), OK, path)
		assert_eq(config.get_value("params", "import_script/path", ""), IMPORT_SCRIPT, path)
		assert_eq(config.get_value("params", "gltf/embedded_image_handling", -1), 1, "%s: extract textures" % path)
		assert_true(config.get_value("params", "meshes/generate_lods", false), path)
		assert_true(config.get_value("params", "skins/use_named_skins", false), path)


func test_every_extracted_texture_is_compressed_and_capped() -> void:
	for model in _models():
		var dir := model.get_base_dir() + "/"
		for texture in ContentIndex.files(dir, ".png"):
			var config := ConfigFile.new()
			assert_eq(config.load(texture + ".import"), OK, texture)
			assert_eq(config.get_value("params", "compress/mode", -1), 2, "%s: VRAM compressed" % texture)
			assert_eq(config.get_value("params", "process/size_limit", 0), MAX_TEXTURE_SIZE, texture)
			assert_true(config.get_value("params", "mipmaps/generate", false), texture)


func test_every_model_fits_the_budget() -> void:
	var rules := RulesData.load_default()
	for path in _models():
		var model: Node = autofree((load(path) as PackedScene).instantiate())
		var size := _size_for(path, rules)
		var triangles := 0
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := (node as MeshInstance3D).mesh
			for surface in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				triangles += indices.size() / 3 if not indices.is_empty() \
					else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var material := mesh.surface_get_material(surface) as BaseMaterial3D
				if material == null:
					continue
				assert_eq(material.cull_mode, BaseMaterial3D.CULL_BACK, "%s: single-sided" % path)
				var texture := material.albedo_texture
				if texture != null:
					assert_lte(maxi(texture.get_width(), texture.get_height()), MAX_TEXTURE_SIZE, path)
		assert_lte(triangles, TRIANGLES_PER_CELL * size * size, "%s: %d triangles" % [path, triangles])


func test_clips_loop_by_name() -> void:
	for path in _models():
		var model: Node = autofree((load(path) as PackedScene).instantiate())
		for node in model.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			for clip in player.get_animation_list():
				var looping := player.get_animation(clip).loop_mode != Animation.LOOP_NONE
				assert_eq(looping, MeshyImportRules.should_loop(clip), "%s: %s" % [path, clip])


func _visual_paths() -> PackedStringArray:
	return ContentIndex.files(UnitVisualCatalog.VISUALS_ROOT)


func test_the_shipped_catalog_has_every_modelled_unit() -> void:
	var ids := UnitVisualCatalog.load_default().ids()
	for id in MODELLED_UNITS:
		assert_true(ids.has(id), String(id))


## A visual mirrors its unit's file: visuals/<faction>/<family>/<id>.tres <-> data/units/<faction>/<family>/<id>.tres.
func test_every_visual_belongs_to_a_unit_at_the_mirrored_path() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		assert_true(units.has(visual.unit_id), "%s: no unit '%s'" % [path, visual.unit_id])
		if units.has(visual.unit_id):
			assert_eq(path.trim_prefix(UnitVisualCatalog.VISUALS_ROOT),
				String(units[visual.unit_id]).trim_prefix(ContentIndex.UNITS_ROOT), "mirrored path")


func test_every_visual_clip_exists_and_core_actions_resolve() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		assert_not_null(visual.scene, path)
		if visual.scene == null:
			continue
		var model: Node = autofree(visual.scene.instantiate())
		var players := model.find_children("*", "AnimationPlayer", true, false)
		assert_false(players.is_empty(), "%s: no AnimationPlayer" % path)
		if players.is_empty():
			continue
		var player := players[0] as AnimationPlayer
		var available := player.get_animation_list()
		for action: StringName in visual.clips:
			var spec: ClipSpec = visual.clips[action]
			assert_true(available.has(String(spec.clip)), "%s: %s -> missing clip '%s'" % [path, action, spec.clip])
			assert_gt(spec.speed, 0.0, "%s: %s speed" % [path, action])
		for action in [UnitAction.IDLE, UnitAction.MOVE, UnitAction.ATTACK_RANGED, UnitAction.HIT, UnitAction.DEATH]:
			assert_not_null(ClipResolver.resolve(visual, action, available), "%s: %s" % [path, action])
		var death := ClipResolver.resolve(visual, UnitAction.DEATH, available)
		if death != null:
			var seconds := death.played_seconds(player.get_animation(death.clip).length)
			assert_between(seconds, 1.0, 2.0, "%s: death takes about 1.5 s" % path)


func test_magi_noviate_shoots_fireballs() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var visual := UnitVisualCatalog.load_default().visual_for(load(units[&"magi_noviate"]))
	var shot := visual.vfx_for(UnitAction.ATTACK_RANGED)
	assert_not_null(shot)
	if shot != null:
		assert_eq(shot.id, &"fireball")
		assert_true(shot.launch != null and shot.travel != null and shot.impact != null, "flare, fireball, burst")


## A melee lunge window is both shares or neither, and brackets the impact (docs/art/unit-models.md).
func test_every_lunge_window_brackets_the_impact() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		for action: StringName in visual.clips:
			var spec: ClipSpec = visual.clips[action]
			var label := "%s: %s" % [path, action]
			assert_gte(spec.reach, 0.0, label)
			assert_eq(spec.lunge_in < 0.0, spec.lunge_out < 0.0, "%s: lunge_in and lunge_out together" % label)
			if spec.lunge_in >= 0.0:
				assert_true(spec.lunge_in <= spec.impact and spec.impact <= spec.lunge_out and spec.lunge_out <= 1.0,
					"%s: lunge_in <= impact <= lunge_out <= 1" % label)


func test_assassin_steps_in_for_both_strikes() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var attack: ClipSpec = UnitVisualCatalog.load_default().visual_for(load(units[&"assassin"])).clips[UnitAction.ATTACK]
	assert_gt(attack.reach, 0.0, "the weapon's reach is known")
	assert_true(attack.lunge_in >= 0.0 and attack.lunge_in < 0.25, "in close before the first thrust (f8 = 0.25)")
	assert_true(attack.lunge_out > 0.6, "still close through the left stab's hold (f21 = 0.66)")


## The daggers are bone-attached meshes (docs/art/unit-models.md), so they follow the hands in every clip.
func test_assassin_stabs_with_both_daggers() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var visual := UnitVisualCatalog.load_default().visual_for(load(units[&"assassin"]))
	assert_not_null(visual)
	if visual == null:
		return
	var model: Node = autofree(visual.scene.instantiate())
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var stab := ClipResolver.resolve(visual, UnitAction.ATTACK_MELEE, player.get_animation_list())
	assert_not_null(stab)
	if stab != null:
		assert_eq(stab.clip, &"Attack_Dual_Stab")
	assert_null(visual.vfx_for(UnitAction.ATTACK_MELEE), "no projectile")
	for dagger in ["DaggerLeft", "DaggerRight"]:
		var mesh := model.find_child(dagger, true, false)
		assert_true(mesh is MeshInstance3D, dagger)
		if mesh != null:
			assert_true(mesh.get_parent() is BoneAttachment3D, "%s follows a hand bone" % dagger)
