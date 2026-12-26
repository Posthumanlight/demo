extends GutTest
## Every shipped melee model really touches every shipped model, orthogonally and diagonally: at each strike its weapon
## ends just inside the target's mesh (docs/art/unit-models.md). Plans the lunge the way AttackAnimation does, then
## measures the depth against the posed mesh itself, not against the hit shapes. New units are covered by themselves.

## Board metres the weapon's tip may be inside the target's surface: it touches, and doesn't come out of the back.
const MIN_DEPTH := 0.0
const MAX_DEPTH := 0.12
const DISTANCES := {"orthogonal": 1.0, "diagonal": sqrt(2.0)}
## Moments of the target's idle checked (it may be anywhere in it when the attack starts).
const IDLE_SHARES: Array[float] = [0.0, 0.35, 0.7]


func _visuals() -> Array:
	return Array(ContentIndex.files(UnitVisualCatalog.VISUALS_ROOT)).map(func(path: String) -> UnitVisualDef: return load(path))


## Footprint size of the visual's unit.
func _size_of(visual: UnitVisualDef, rules: RulesData) -> int:
	var units: Dictionary = ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT).value
	return (rules.unit_types.get_type(load(units[visual.unit_id])).value as UnitType).size


## The target's mesh at `share` of its idle, in its figure's space (front = +Z, board metres).
func _posed_target(measurer: ContactMeasurer, visual: UnitVisualDef, share: float) -> PackedVector3Array:
	measurer.pose(visual.clips[UnitAction.IDLE], share)
	var to_board := Basis(Vector3.UP, deg_to_rad(visual.yaw_degrees)) * measurer.board_scale()
	var vertices := measurer.body_vertices()
	for v in vertices.size():
		vertices[v] = to_board * vertices[v]
	return vertices


func test_every_melee_weapon_touches_every_model() -> void:
	var rules := RulesData.load_default()
	var checked := 0
	for target_visual: UnitVisualDef in _visuals():
		var target := ModelFigure.create(target_visual)
		add_child(target)
		await wait_process_frames(2)  # standing in its idle, as on the board (not in the model's rest pose)
		var measurer := ContactMeasurer.open(target_visual, self)
		var meshes := IDLE_SHARES.map(func(share: float) -> PackedVector3Array:
			return _posed_target(measurer, target_visual, share))
		for attacker_visual: UnitVisualDef in _visuals():
			var attacker := ModelFigure.create(attacker_visual)
			add_child(attacker)
			var options := attacker.melee_options(UnitAction.ATTACK_MELEE)
			var apart := (_size_of(attacker_visual, rules) + _size_of(target_visual, rules)) * 0.5
			for direction: String in DISTANCES:
				var distance: float = apart * DISTANCES[direction]
				var timing := attacker.play(UnitAction.ATTACK_MELEE, MeleeLunge.choose(options, distance, target.hit_volume()))
				if timing.strike_count() == 0:
					continue
				var lunge := MeleeLunge.plan(timing, distance, attacker.hit_volume(), attacker.top_height(), target.hit_volume())
				for strike in timing.strike_count():
					var label := "%s -> %s, %s, strike %d" % [attacker_visual.unit_id, target_visual.unit_id, direction, strike + 1]
					var tip := timing.strike_tips[strike]
					var depths: Array[float] = []
					for mesh: PackedVector3Array in meshes:
						# The tip in the space of the target, which faces the attacker.
						var reached := distance - tip.z - lunge.offset_at(timing.strike_times[strike])
						var front := -INF
						for z in ContactMeasurer.surface_depths(mesh, measurer.triangles(), -tip.x, tip.y):
							front = maxf(front, z)
						depths.append(front - reached)
						assert_between(front - reached, MIN_DEPTH, MAX_DEPTH, label)
						checked += 1
					gut.p("[DEPTH] %s: step %+.2f m, %s cm" % [label, lunge.offset_at(timing.strike_times[strike]),
						depths.map(func(depth: float) -> String: return "%.1f" % (depth * 100.0))])
			attacker.free()
		measurer.model.free()
		target.free()
	assert_gt(checked, 0, "there are melee models to check")


## Hooves of a unit that walks into its strike, and the most one may slide while it stands (board metres).
const HOOVES: Array[String] = ["frontToe.L", "frontToe.R", "rearToe.L", "rearToe.R"]
const STANDING := 0.012
const MAX_SLIDE := 0.1


## The board moves a melee attacker toward its target and back; its clip has to walk that way. A hoof on the ground stays
## where it is, against targets of every size from every side.
func test_katafractes_steps_instead_of_sliding() -> void:
	var visual: UnitVisualDef = load(ContentIndex.paths_by_stem(UnitVisualCatalog.VISUALS_ROOT).value[&"katafractes"])
	var figure := ModelFigure.create(visual)
	add_child_autofree(figure)
	await wait_process_frames(2)
	var measurer := ContactMeasurer.open(visual, self)
	var options := figure.melee_options(UnitAction.ATTACK_MELEE)
	var specs := visual.melee_specs()
	assert_eq(options.size(), specs.size())
	var scale := measurer.board_scale()
	for size: int in [1, 2, 3]:
		var target := HitVolume.new().add(Vector3.ZERO, Vector3(0.0, 1.0 + 0.3 * size, 0.0), 0.18 + 0.32 * (size - 1))
		for aside: float in [0.0, 0.5, 1.0, (size + 2) * 0.5]:
			var distance := Vector2((size + 2) * 0.5, aside).length()
			var option := MeleeLunge.choose(options, distance, target)
			var lunge := MeleeLunge.plan(options[option], distance, figure.hit_volume(), figure.top_height(), target)
			var worst := 0.0
			var ground := {}
			var from := {}
			var samples := ceili(options[option].duration * 60.0)
			for i in samples + 1:
				measurer.pose(specs[option], float(i) / samples)
				var moved := lunge.offset_at(options[option].duration * i / samples)
				for hoof in HOOVES:
					var at := (measurer.skeleton.global_transform
						* measurer.skeleton.get_bone_global_pose(measurer.skeleton.find_bone(hoof))).origin * scale
					ground[hoof] = ground.get(hoof, at.y)
					if absf(at.y - ground[hoof]) > STANDING:
						from.erase(hoof)
						continue
					from[hoof] = from.get(hoof, at.z + moved)
					worst = maxf(worst, absf(at.z + moved - from[hoof]))
			var step := lunge.offset_at(options[option].strike_times[0])
			gut.p("[SLIDE] size %d, %.1f aside: step %.2f, clip for %.2f, slides %.3f" % [size, aside, step,
				options[option].step, worst])
			assert_lt(worst, MAX_SLIDE, "size %d, %.1f aside" % [size, aside])
	measurer.model.free()
