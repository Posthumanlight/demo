extends GutTest
## MeshyImportRules: what the unit-model import does to every Meshy .glb (loops, single-sided materials).


func test_locomotion_and_idle_clips_loop() -> void:
	for clip in ["Idle_12", "Running", "Walking", "Casual_Walk"]:
		assert_true(MeshyImportRules.should_loop(clip), clip)


func test_one_shot_clips_do_not_loop() -> void:
	for clip in ["Hit_Reaction_1", "Strangled_and_Fall_Forward", "Talk_with_Right_Hand_Open"]:
		assert_false(MeshyImportRules.should_loop(clip), clip)


func _model() -> Node3D:
	var root := Node3D.new()
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	for clip in ["Idle_12", "Hit_Reaction_1"]:
		var animation := Animation.new()
		animation.loop_mode = Animation.LOOP_PINGPONG
		library.add_animation(clip, animation)
	player.add_animation_library(&"", library)
	root.add_child(player)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	mesh_instance.mesh = mesh
	root.add_child(mesh_instance)
	return autofree(root)


func test_apply_sets_loop_modes() -> void:
	var root := _model()
	MeshyImportRules.apply(root)
	var player := root.get_child(0) as AnimationPlayer
	assert_eq(player.get_animation(&"Idle_12").loop_mode, Animation.LOOP_LINEAR)
	assert_eq(player.get_animation(&"Hit_Reaction_1").loop_mode, Animation.LOOP_NONE)


func test_apply_makes_materials_single_sided() -> void:
	var root := _model()
	MeshyImportRules.apply(root)
	var mesh := (root.get_child(1) as MeshInstance3D).mesh
	assert_eq((mesh.surface_get_material(0) as BaseMaterial3D).cull_mode, BaseMaterial3D.CULL_BACK)
