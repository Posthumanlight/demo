extends GutTest
## Shipped unit models and visuals: the import pipeline ran on every model, the models fit the Android budget,
## and every visual's clips exist (docs/art/unit-models.md).

const MODELS_ROOT := "res://assets/units/"
const IMPORT_SCRIPT := "res://tools/import/meshy_unit_import.gd"
## Triangle budget per unit model, times footprint size squared.
const TRIANGLES_PER_CELL := 6000
const MAX_TEXTURE_SIZE := 1024
## Hit shapes are read on every melee attack.
const MAX_HURT_CAPSULES := 16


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


## Its own or its base's. Any shipped unit can stand on a battlefield or guard something on the world map.
func test_every_shipped_unit_has_a_visual() -> void:
	var catalog := UnitVisualCatalog.load_default()
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		assert_not_null(catalog.visual_for(load(path)), path)


## A visual mirrors its unit's file: visuals/<faction>/<family>/<id>.tres <-> data/units/<faction>/<family>/<id>.tres.
func test_every_visual_belongs_to_a_unit_at_the_mirrored_path() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		assert_true(units.has(visual.unit_id), "%s: no unit '%s'" % [path, visual.unit_id])
		if units.has(visual.unit_id):
			assert_eq(path.trim_prefix(UnitVisualCatalog.VISUALS_ROOT),
				String(units[visual.unit_id]).trim_prefix(ContentIndex.UNITS_ROOT), "mirrored path")


## Every clip spec of a visual by a label for messages: one per action, then the melee attack's clips for longer steps.
func _specs(visual: UnitVisualDef) -> Dictionary:
	var specs := {}
	for action: StringName in visual.clips:
		specs[String(action)] = visual.clips[action]
	for spec in visual.attack_steps:
		specs["attack_steps %.2f" % spec.step] = spec
	return specs


## Clips for longer steps are in order, after the one in `clips`, and have strikes to choose them by.
func test_attack_steps_are_in_order() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		var previous := -INF
		for spec in visual.melee_specs() if not visual.attack_steps.is_empty() else []:
			assert_gt(spec.step, previous, path)
			assert_gt(spec.strikes.size(), 0, path)
			previous = spec.step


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
		var specs := _specs(visual)
		for action: String in specs:
			var spec: ClipSpec = specs[action]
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


## A melee lunge window is both shares or neither, and holds every strike (docs/art/unit-models.md).
func test_every_lunge_window_holds_the_strikes_in_order() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		var specs := _specs(visual)
		for action: String in specs:
			var spec: ClipSpec = specs[action]
			var label := "%s: %s" % [path, action]
			assert_eq(spec.lunge_in < 0.0, spec.lunge_out < 0.0, "%s: lunge_in and lunge_out together" % label)
			var previous := maxf(spec.lunge_in, 0.0)
			for strike in spec.strikes:
				assert_gt(strike.at, previous, "%s: strikes in order, after lunge_in" % label)
				previous = strike.at
			if spec.lunge_out >= 0.0:
				assert_true(previous <= spec.lunge_out and spec.lunge_out <= 1.0, "%s: ... <= lunge_out <= 1" % label)


## Any unit can be the target of a melee attack, so every model has hit shapes, on bones it really has.
func test_every_visual_has_a_hurt_body() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		var body := visual.hurt_body
		assert_not_null(body, "%s: run tools/measure_unit_contact.gd" % path)
		if body == null:
			continue
		assert_between(body.size(), 1, MAX_HURT_CAPSULES, path)
		assert_eq([body.from.size(), body.to.size(), body.radii.size()], [body.size(), body.size(), body.size()], path)
		var model: Node = autofree(visual.scene.instantiate())
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for bone in body.bones:
			assert_gte(skeleton.find_bone(bone), 0, "%s: bone '%s'" % [path, bone])


## The visuals of units whose basic attack is melee, by path.
func _melee_visuals() -> PackedStringArray:
	var rules := RulesData.load_default()
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var found := PackedStringArray()
	for path in _visual_paths():
		var type: UnitType = rules.unit_types.get_type(load(units[(load(path) as UnitVisualDef).unit_id])).value
		if type.base_stats[rules.stats.index_of(StatIds.ATTACK_RANGE)] == 1:
			found.append(path)
	return found


## Every melee attack says when and where it strikes, at a height an infantry body has, whoever strikes: big units
## must strike down.
func test_every_melee_attack_has_strikes_at_body_height() -> void:
	assert_gt(_melee_visuals().size(), 0)
	for path in _melee_visuals():
		var visual: UnitVisualDef = load(path)
		var measurer := ContactMeasurer.open(visual, self)
		for spec in visual.melee_specs():
			assert_gt(spec.strikes.size(), 0, "%s: run tools/measure_unit_contact.gd" % path)
			for strike in spec.strikes:
				assert_between(strike.tip.y * measurer.board_scale(), 0.3, 1.2, "%s: height at %.3f" % [path, strike.at])
		measurer.model.free()


## The stored strikes are where the model's weapon really is: re-measure after changing a clip.
func test_every_strike_matches_the_model() -> void:
	for path in _visual_paths():
		var visual: UnitVisualDef = load(path)
		var measurer := ContactMeasurer.open(visual, self)
		var specs := _specs(visual)
		for action: String in specs:
			for strike: StrikeMark in specs[action].strikes:
				measurer.pose(specs[action], strike.at)
				for point: Vector3 in [strike.base, strike.tip]:
					assert_lt(measurer.distance_to_model(point) * measurer.board_scale(), 0.02,
						"%s: %s at %.3f" % [path, action, strike.at])
		measurer.model.free()


func test_assassin_strikes_twice_in_close() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	var attack: ClipSpec = UnitVisualCatalog.load_default().visual_for(load(units[&"assassin"])).clips[UnitAction.ATTACK]
	assert_eq(attack.strikes.size(), 2, "the right thrust, then the left stab")
	assert_true(attack.lunge_in >= 0.0 and attack.lunge_in < 0.25, "steps in during the coil")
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


## Magi Synesis' staff is a bone-attached mesh in her right hand, light enough for a prop, and her attack is a ranged cast
## of the family's fireball.
func test_magi_synesis_casts_with_the_staff_in_her_hand() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	assert_true(units.has(&"magi_synesis"), "no unit file")
	if not units.has(&"magi_synesis"):
		return
	var visual := UnitVisualCatalog.load_default().visual_for(load(units[&"magi_synesis"]))
	assert_eq(visual.unit_id, &"magi_synesis", "her own visual, not her base's")
	var model: Node = autofree(visual.scene.instantiate())
	var staff := model.find_child("Staff", true, false) as MeshInstance3D
	assert_not_null(staff, "a mesh of its own")
	if staff == null:
		return
	var holder := staff.get_parent() as BoneAttachment3D
	assert_not_null(holder, "the staff follows a bone")
	if holder != null:
		assert_eq(holder.bone_name, "hand.R")
	var triangles := 0
	for surface in staff.mesh.get_surface_count():
		triangles += (staff.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_between(triangles, 300, 600, "a low-poly prop")
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var cast := ClipResolver.resolve(visual, UnitAction.ATTACK_RANGED, player.get_animation_list())
	assert_not_null(cast)
	if cast != null:
		assert_eq(cast.clip, &"Attack_Staff_Cast")
	var shot := visual.vfx_for(UnitAction.ATTACK_RANGED)
	assert_not_null(shot)
	if shot != null:
		assert_eq(shot.id, &"fireball")


## The Katafractes is a rider and his horse in one skinned mesh, because the game reads one skeleton and one body
## (docs/art/unit-models.md, Mounted units). His lance follows his right hand and strikes once.
func test_katafractes_rides_with_a_lance() -> void:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	assert_true(units.has(&"katafractes"), "no unit file")
	if not units.has(&"katafractes"):
		return
	var visual := UnitVisualCatalog.load_default().visual_for(load(units[&"katafractes"]))
	assert_not_null(visual)
	if visual == null:
		return
	var model: Node = autofree(visual.scene.instantiate())
	assert_eq(model.find_children("*", "Skeleton3D", true, false).size(), 1, "one skeleton")
	var skinned := model.find_children("*", "MeshInstance3D", true, false).filter(
		func(mesh: MeshInstance3D) -> bool: return mesh.skin != null)
	assert_eq(skinned.size(), 1, "one body")
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	assert_eq(skeleton.get_bone_name(skeleton.get_bone_parent(skeleton.find_bone("rider_hips"))), "spine2", "in the saddle")
	var lance := model.find_child("Lance", true, false) as MeshInstance3D
	assert_not_null(lance, "a mesh of its own")
	if lance != null:
		var holder := lance.get_parent() as BoneAttachment3D
		assert_not_null(holder, "the lance follows a bone")
		if holder != null:
			assert_eq(holder.bone_name, "rider_hand.R")
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var clips := {
		UnitAction.IDLE: &"Idle_Mounted", UnitAction.MOVE: &"Run_Mounted", UnitAction.ATTACK_MELEE: &"Attack_Lance",
		UnitAction.HIT: &"Hit_Mounted", UnitAction.DEATH: &"Death_Mounted",
	}
	for action: StringName in clips:
		var spec := ClipResolver.resolve(visual, action, player.get_animation_list())
		assert_not_null(spec, String(action))
		if spec != null:
			assert_eq(spec.clip, clips[action])
	assert_gt(visual.attack_steps.size(), 0, "footwork for longer steps")
	for spec in visual.melee_specs():
		assert_eq(spec.strikes.size(), 1, "one heavy thrust")


## A picture is optional: without one its initials are shown (UnitBadge).
func test_portraits_are_square_and_stay_clean_when_small() -> void:
	var catalog := UnitVisualCatalog.load_default()
	var pictures := 0
	for id in catalog.ids():
		var portrait := load(ContentIndex.paths_by_stem(UnitVisualCatalog.VISUALS_ROOT).value[id]).portrait as Texture2D
		if portrait == null:
			continue
		pictures += 1
		assert_eq(portrait.get_size(), Vector2(128, 128), id)
		assert_true(portrait.get_image().has_mipmaps(), "%s: turn on mipmaps in the import settings" % id)
	assert_gt(pictures, 0)
