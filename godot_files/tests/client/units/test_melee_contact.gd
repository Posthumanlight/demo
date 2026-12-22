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
			var timing := attacker.play(UnitAction.ATTACK_MELEE)
			var apart := (_size_of(attacker_visual, rules) + _size_of(target_visual, rules)) * 0.5
			for direction: String in DISTANCES:
				var distance: float = apart * DISTANCES[direction]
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
