extends GutTest
## ModelFigure: plays a model's clips for semantic actions, returns to idle, holds the death pose.

var _figure: ModelFigure


func _def(clips: Dictionary) -> UnitVisualDef:
	var def := UnitVisualDef.new()
	def.unit_id = &"fake"
	def.scene = FakeModel.build({"Idle": 2.0, "Atk": 1.0, "Die": 4.0, "Run": 0.5}, ["Idle", "Run"])
	def.height = 1.3
	for action: StringName in clips:
		def.clips[action] = clips[action]
	return def


func _spec(clip: StringName, speed := 1.0, to := -1.0, loop := false) -> ClipSpec:
	var spec := ClipSpec.new()
	spec.clip = clip
	spec.speed = speed
	spec.to_seconds = to
	spec.loop = loop
	return spec


func _standard_def() -> UnitVisualDef:
	return _def({
		UnitAction.IDLE: _spec(&"Idle", 1.0, -1.0, true),
		UnitAction.ATTACK: _spec(&"Atk", 2.0),
		UnitAction.DEATH: _spec(&"Die", 1.0, 2.0),
		UnitAction.MOVE: _spec(&"Run", 1.0, -1.0, true),
	})


func _spawn(def: UnitVisualDef) -> ModelFigure:
	_figure = ModelFigure.create(def)
	add_child_autofree(_figure)
	return _figure


func _shown() -> StringName:
	return FakeModel.player_of(_figure).assigned_animation


func test_fit_scale() -> void:
	assert_almost_eq(ModelFigure.fit_scale(2.0, 1.3), 0.65, 0.0001)
	assert_eq(ModelFigure.fit_scale(0.0, 1.3), 1.0, "a flat model is not scaled")


func test_model_is_scaled_to_the_visual_height() -> void:
	_spawn(_standard_def())
	assert_almost_eq(_figure.top_height(), 1.3, 0.0001)
	assert_almost_eq(_figure.model_height(), 1.3, 0.001)


## Without hit shapes the body is an upright capsule. FakeModel's box is 0.6 wide and 0.4 deep, scaled by 1.3 / 2.0:
## the smaller half-side is the radius.
func test_without_hit_shapes_the_volume_comes_from_the_bounds() -> void:
	_spawn(_standard_def())
	for height: float in [0.1, 0.7, 1.3]:
		assert_almost_eq(_figure.hit_volume().front_at(height), 0.2 * 0.65, 0.0001)


## `scene` plus a skeleton with one bone, "Chest", 1 m up.
func _with_chest(scene: PackedScene) -> PackedScene:
	var root: Node3D = scene.instantiate()
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.add_bone("Chest")
	skeleton.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)))
	skeleton.reset_bone_poses()
	root.add_child(skeleton)
	skeleton.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func _chest_body(bone := "Chest") -> HurtBody:
	var body := HurtBody.new()
	body.bones = PackedStringArray([bone])
	body.from = PackedVector3Array([Vector3(-0.1, 0.0, 0.0)])
	body.to = PackedVector3Array([Vector3(0.1, 0.0, 0.0)])
	body.radii = PackedFloat32Array([0.2])
	return body


func test_hit_shapes_are_scaled_and_follow_their_bones() -> void:
	var def := _standard_def()
	def.scene = _with_chest(def.scene)
	def.hurt_body = _chest_body()
	_spawn(def)
	assert_almost_eq(_figure.hit_volume().front_at(0.65), 0.2 * 0.65, 0.0001)
	var skeleton := _figure.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skeleton.set_bone_pose_position(0, Vector3(0.0, 1.0, 0.5))
	assert_almost_eq(_figure.hit_volume().front_at(0.65), (0.2 + 0.5) * 0.65, 0.0001, "the live pose, not the rest")


func test_hit_shapes_turn_with_the_visuals_yaw() -> void:
	var def := _standard_def()
	def.scene = _with_chest(def.scene)
	def.hurt_body = _chest_body()
	def.yaw_degrees = 90.0
	_spawn(def)
	assert_almost_eq(_figure.hit_volume().front_at(0.65), (0.1 + 0.2) * 0.65, 0.0001, "its side is now its front")


## A re-exported model without the bone degrades to the bounds instead of breaking playback.
func test_hit_shapes_on_missing_bones_fall_back_to_the_bounds() -> void:
	var def := _standard_def()
	def.scene = _with_chest(def.scene)
	def.hurt_body = _chest_body("Gone")
	_spawn(def)
	assert_almost_eq(_figure.hit_volume().front_at(0.65), 0.2 * 0.65, 0.0001)


## A prop bound to a bone (a weapon) neither heightens nor widens the body.
func test_props_on_bones_are_not_part_of_the_body() -> void:
	var def := _standard_def()
	def.scene = _with_tall_prop(def.scene)
	_spawn(def)
	assert_almost_eq(_figure.model_height(), 1.3, 0.001)
	assert_almost_eq(_figure.hit_volume().front_at(0.65), 0.2 * 0.65, 0.0001)


func _strike(at: float, tip: Vector3) -> StrikeMark:
	var mark := StrikeMark.new()
	mark.at = at
	mark.base = tip - Vector3(0.0, 0.0, 0.4)
	mark.tip = tip
	return mark


func test_an_attack_reports_its_scaled_strikes_and_lunge_window() -> void:
	var attack := _spec(&"Atk", 2.0)  # 0.5 s played
	attack.strikes = [_strike(0.4, Vector3(0.0, 1.0, 1.0)), _strike(0.6, Vector3(0.2, 1.0, 1.2))]
	attack.lunge_in = 0.2
	attack.lunge_out = 0.8
	var def := _def({UnitAction.IDLE: _spec(&"Idle", 1.0, -1.0, true), UnitAction.ATTACK: attack})
	_spawn(def)
	var timing := _figure.play(UnitAction.ATTACK_MELEE)
	assert_eq(timing.strike_count(), 2)
	assert_almost_eq(timing.strike_times[0], 0.2, 0.0001)
	assert_almost_eq(timing.strike_times[1], 0.3, 0.0001)
	assert_almost_eq(timing.strike_tips[1].distance_to(Vector3(0.2, 1.0, 1.2) * 0.65), 0.0, 0.0001,
		"model units x the figure's scale")
	assert_almost_eq(timing.strike_bases[0].distance_to(Vector3(0.0, 1.0, 0.6) * 0.65), 0.0, 0.0001)
	assert_almost_eq(timing.lunge_in, 0.1, 0.0001)
	assert_almost_eq(timing.lunge_out, 0.4, 0.0001)
	assert_almost_eq(timing.impact, 0.3, 0.0001, "the last strike is the impact")


func test_strikes_turn_with_the_visuals_yaw() -> void:
	var attack := _spec(&"Atk")
	attack.strikes = [_strike(0.5, Vector3(1.0, 1.0, 0.0))]
	var def := _def({UnitAction.IDLE: _spec(&"Idle", 1.0, -1.0, true), UnitAction.ATTACK: attack})
	def.yaw_degrees = -90.0
	_spawn(def)
	var timing := _figure.play(UnitAction.ATTACK_MELEE)
	assert_almost_eq(timing.strike_tips[0].distance_to(Vector3(0.0, 0.65, 0.65)), 0.0, 0.0001, "+X turned to the front")


func test_a_clip_without_strikes_or_a_window_reports_none() -> void:
	_spawn(_standard_def())
	var timing := _figure.play(UnitAction.ATTACK_MELEE)
	assert_eq(timing.strike_count(), 0)
	assert_false(timing.has_lunge_window())


## Clips blend into each other instead of snapping (a hit reaction starts from the pose the target is in).
func test_clips_blend() -> void:
	_spawn(_standard_def())
	assert_almost_eq(FakeModel.player_of(_figure).playback_default_blend_time, ModelFigure.BLEND_SECONDS, 0.0001)


## `scene` plus a skeleton holding a 5 m tall, 3 m wide mesh on a bone attachment.
func _with_tall_prop(scene: PackedScene) -> PackedScene:
	var root: Node3D = scene.instantiate()
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.add_bone("Hand")
	root.add_child(skeleton)
	skeleton.owner = root
	var attachment := BoneAttachment3D.new()
	attachment.name = "HandAttachment"
	skeleton.add_child(attachment)
	attachment.owner = root
	attachment.bone_name = "Hand"
	var prop := MeshInstance3D.new()
	prop.name = "Prop"
	var box := BoxMesh.new()
	box.size = Vector3(3.0, 5.0, 3.0)
	prop.mesh = box
	prop.position = Vector3(0.0, 4.0, 0.0)
	attachment.add_child(prop)
	prop.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func test_idles_after_creation() -> void:
	_spawn(_standard_def())
	await wait_process_frames(1)
	assert_eq(_shown(), &"Idle")


func test_ranged_attack_plays_the_attack_clip_then_returns_to_idle() -> void:
	_spawn(_standard_def())
	await wait_process_frames(1)
	var timing := _figure.play(UnitAction.ATTACK_RANGED)
	assert_eq(_shown(), &"Atk")
	assert_almost_eq(timing.duration, 0.5, 0.0001)
	assert_almost_eq(timing.impact, 0.25, 0.0001)
	await wait_seconds(0.7)
	assert_eq(_shown(), &"Idle")


func test_unmapped_action_plays_nothing() -> void:
	_spawn(_standard_def())
	await wait_process_frames(1)
	var timing := _figure.play(UnitAction.HIT)
	assert_true(timing.is_none())
	assert_eq(_shown(), &"Idle")


func test_death_interrupting_an_attack_holds_the_death_pose() -> void:
	_spawn(_standard_def())
	await wait_process_frames(1)
	_figure.play(UnitAction.ATTACK)
	var timing := _figure.play(UnitAction.DEATH)
	assert_almost_eq(timing.duration, 2.0, 0.0001)
	await wait_seconds(2.5)
	assert_eq(_shown(), &"Die", "never back to idle after death")
	assert_true(_figure.play(UnitAction.IDLE).is_none(), "a dead figure plays nothing")
	_figure.set_moving(true)
	assert_eq(_shown(), &"Die")


func test_a_clip_missing_from_the_model_plays_nothing() -> void:
	_spawn(_def({UnitAction.IDLE: _spec(&"Idle", 1.0, -1.0, true), UnitAction.ATTACK: _spec(&"Missing")}))
	await wait_process_frames(1)
	assert_true(_figure.play(UnitAction.ATTACK).is_none())
	assert_eq(_shown(), &"Idle")


func test_moving_toggles_the_move_clip() -> void:
	_spawn(_standard_def())
	await wait_process_frames(1)
	_figure.set_moving(true)
	assert_eq(_shown(), &"Run")
	_figure.set_moving(false)
	assert_eq(_shown(), &"Idle")


func test_a_model_without_clips_still_builds() -> void:
	var def := UnitVisualDef.new()
	def.scene = FakeModel.build({})
	_spawn(def)
	await wait_process_frames(1)
	assert_true(_figure.play(UnitAction.ATTACK).is_none())


## For figures that only stand there: a map full of them costs nothing per frame.
func test_a_frozen_figure_holds_the_idle_pose() -> void:
	_spawn(_standard_def())
	_figure.freeze()
	var player := FakeModel.player_of(_figure)
	var at := player.current_animation_position
	await wait_process_frames(5)
	assert_eq(_shown(), &"Idle")
	assert_eq(player.current_animation_position, at)
	assert_false(player.can_process())
