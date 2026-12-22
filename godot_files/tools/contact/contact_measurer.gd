class_name ContactMeasurer
extends RefCounted
## Measures a unit visual's model for melee contact (docs/art/unit-models.md, Melee contact): where its weapons are at each
## moment of a clip (StrikeMark) and the hit shapes of its body (HurtBody). Used by tools/measure_unit_contact.gd and by
## the tests that compare the stored numbers with the model. Dev-only.
##
## Poses the model on its AnimationPlayer and skins the mesh here on the CPU: the engine's own
## `bake_mesh_from_current_skeleton_pose` needs a renderer, and this runs headless. All results are in model units, in
## the model root's space (front = +Z before the visual's yaw).

## Bones whose skin is not part of the body a weapon stops at (case-insensitive parts of the name).
const LIMBS: Array[String] = ["arm", "hand", "shoulder", "clavicle", "thumb", "index", "middle", "ring", "pinky",
	"finger", "weapon"]
## The body is cut into this many slices from the ground to its top.
const SLICES := 8
## Points of the front surface scanned per slice: columns across, rows up.
const COLUMNS := 40
const ROWS := 5
## A column thinner than this share of the height is an edge, not the body.
const MIN_THICKNESS := 0.023
const MIN_RADIUS := 0.03
## Radii (shares of half the slice's depth) and widths (shares of half its width) tried for the best front.
const FIT_RADII: Array[float] = [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.15, 1.3]
const FIT_WIDTHS: Array[float] = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]
## Clip positions sampled when looking for strikes, per second.
const SAMPLES_PER_SECOND := 48.0
## A strike: the weapon is within STRIKE_TOLERANCE (share of the model's height) of a local peak of its reach that is
## at least STRIKE_SHARE of its longest.
const STRIKE_SHARE := 0.85
const STRIKE_TOLERANCE := 0.012

var model: Node3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var height := 0.0
var _visual: UnitVisualDef
var _skin: Skin
## The skinned mesh: rest vertices, up to 4 or 8 influences each, triangles and each vertex's heaviest bone.
var _vertices := PackedVector3Array()
var _influences := 0
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _triangles := PackedInt32Array()
var _dominant := PackedInt32Array()
var _binds: Array[Transform3D] = []
## Meshes bound to a bone (held weapons): [mesh instance, bone index].
var _props: Array = []


## Adds the visual's model under `host` (it must be in the tree to be posed). Free `model` when done.
static func open(visual: UnitVisualDef, host: Node) -> ContactMeasurer:
	var measurer := new()
	measurer._visual = visual
	measurer.model = visual.scene.instantiate()
	host.add_child(measurer.model)
	measurer.player = measurer.model.find_children("*", "AnimationPlayer", true, false)[0]
	measurer.skeleton = measurer.model.find_children("*", "Skeleton3D", true, false)[0]
	measurer._read_meshes()
	return measurer


## Model units -> board metres.
func board_scale() -> float:
	return ModelFigure.fit_scale(height, _visual.height)


## Poses the model `share` of the way through `spec`'s played section.
func pose(spec: ClipSpec, share: float) -> void:
	var end := spec.end_seconds(player.get_animation(spec.clip).length)
	player.play(spec.clip, 0.0)
	player.seek(lerpf(spec.from_seconds, end, share), true)
	player.pause()


## The body's vertices on the current pose.
func body_vertices() -> PackedVector3Array:
	var pose_of: Array[Transform3D] = []
	for i in _binds.size():
		pose_of.append(_to_model(skeleton) * skeleton.get_bone_global_pose(_bind_bone(i)) * _binds[i])
	var posed := PackedVector3Array()
	posed.resize(_vertices.size())
	for v in _vertices.size():
		var at := Vector3.ZERO
		for k in range(v * _influences, (v + 1) * _influences):
			if _weights[k] > 0.0:
				at += (pose_of[_bones[k]] * _vertices[v]) * _weights[k]
		posed[v] = at
	return posed


func triangles() -> PackedInt32Array:
	return _triangles


## The body's triangles without the limbs (LIMBS).
func torso_triangles() -> PackedInt32Array:
	var is_limb: Array[bool] = []
	for i in _binds.size():
		var bone_name := skeleton.get_bone_name(_bind_bone(i)).to_lower()
		is_limb.append(LIMBS.any(func(part: String) -> bool: return bone_name.contains(part)))
	var kept := PackedInt32Array()
	for t in range(0, _triangles.size(), 3):
		if not (is_limb[_dominant[_triangles[t]]] or is_limb[_dominant[_triangles[t + 1]]]
				or is_limb[_dominant[_triangles[t + 2]]]):
			kept.append_array([_triangles[t], _triangles[t + 1], _triangles[t + 2]])
	return kept


## The held weapons' vertices on the current pose, one array per weapon: every mesh on a bone attachment, or, for a
## weapon that is part of the body's mesh, the skin of `weapon_bone`.
func weapon_vertices(weapon_bone := "") -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	if weapon_bone != "":
		var posed := body_vertices()
		var own := PackedVector3Array()
		for v in posed.size():
			if skeleton.get_bone_name(_bind_bone(_dominant[v])) == weapon_bone:
				own.append(posed[v])
		if not own.is_empty():
			found.append(own)
		return found
	for prop: Array in _props:
		var instance: MeshInstance3D = prop[0]
		var to_model := _to_model(skeleton) * skeleton.get_bone_global_pose(prop[1]) * instance.transform
		var vertices := PackedVector3Array()
		for surface in instance.mesh.get_surface_count():
			for vertex: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				vertices.append(to_model * vertex)
		found.append(vertices)
	return found


## [base, tip] of a weapon: its vertex farthest to the front, and the one farthest from that.
static func weapon_line(vertices: PackedVector3Array, forward := Vector3.BACK) -> PackedVector3Array:
	var tip := vertices[0]
	for vertex in vertices:
		if vertex.dot(forward) > tip.dot(forward):
			tip = vertex
	var base := tip
	for vertex in vertices:
		if vertex.distance_squared_to(tip) > base.distance_squared_to(tip):
			base = vertex
	return PackedVector3Array([base, tip])


## The model-space direction that is the unit's front (the visual turns the model by its yaw).
func forward() -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(-_visual.yaw_degrees)) * Vector3.BACK


## Each weapon's reach (model units in front of the origin) over the clip: one PackedFloat32Array per weapon, sampled
## evenly from the section's start to its end.
func reach_curves(spec: ClipSpec, weapon_bone := "") -> Array[PackedFloat32Array]:
	var curves: Array[PackedFloat32Array] = []
	var samples := sample_count(spec)
	for i in samples + 1:
		pose(spec, float(i) / samples)
		var weapons := weapon_vertices(weapon_bone)
		curves.resize(weapons.size())
		for w in weapons.size():
			curves[w].append(weapon_line(weapons[w], forward())[1].dot(forward()))
	return curves


func sample_count(spec: ClipSpec) -> int:
	var length := player.get_animation(spec.clip).length
	return maxi(ceili((spec.end_seconds(length) - spec.from_seconds) * SAMPLES_PER_SECOND), 1)


## The strikes the clip seems to have, in order: the moment each weapon first gets to a peak of its reach. A suggestion:
## the author checks them against the clip.
func suggest_strikes(spec: ClipSpec, weapon_bone := "") -> Array[StrikeMark]:
	var marks: Array[StrikeMark] = []
	var curves := reach_curves(spec, weapon_bone)
	for w in curves.size():
		for i in peak_starts(curves[w], STRIKE_SHARE, height * STRIKE_TOLERANCE):
			marks.append(measure_strike(spec, float(i) / (curves[w].size() - 1), w, weapon_bone))
	marks.sort_custom(func(a: StrikeMark, b: StrikeMark) -> bool: return a.at < b.at)
	return marks


## Weapon `weapon`'s line at `share` of the clip.
func measure_strike(spec: ClipSpec, share: float, weapon: int, weapon_bone := "") -> StrikeMark:
	pose(spec, share)
	var line := weapon_line(weapon_vertices(weapon_bone)[weapon], forward())
	var mark := StrikeMark.new()
	mark.at = snappedf(share, 0.001)
	mark.base = line[0].snappedf(0.001)
	mark.tip = line[1].snappedf(0.001)
	return mark


## Indices where `curve` first comes within `tolerance` of a peak that is at least `share` of its maximum. Peaks count
## as separate when the curve drops below `share` of the maximum between them.
static func peak_starts(curve: PackedFloat32Array, share: float, tolerance: float) -> PackedInt32Array:
	var starts := PackedInt32Array()
	var highest := -INF
	for value in curve:
		highest = maxf(highest, value)
	var i := 0
	while i < curve.size():
		if curve[i] < highest * share:
			i += 1
			continue
		var end := i
		var peak := curve[i]
		while end < curve.size() and curve[end] >= highest * share:
			peak = maxf(peak, curve[end])
			end += 1
		while curve[i] < peak - tolerance:
			i += 1
		starts.append(i)
		i = end
	return starts


## The body's hit shapes, from its pose at the start of `idle`: each slice of the torso, head and legs becomes a capsule
## lying across it, following its front, bound to the bone that moves most of it.
func measure_body(idle: ClipSpec) -> HurtBody:
	pose(idle, 0.0)
	# Work in a space where the unit's front is +Z.
	var turn := Basis(Vector3.UP, deg_to_rad(_visual.yaw_degrees))
	var posed := body_vertices()
	for v in posed.size():
		posed[v] = turn * posed[v]
	var torso := torso_triangles()
	var body := HurtBody.new()
	for slice in SLICES:
		var middle := (slice + 0.5) * height / SLICES
		var capsule := _slice_capsule(posed, torso, middle)
		if capsule.is_empty():
			continue
		var bone := _bone_of_slice(posed, torso, middle)
		var to_bone := (_to_model(skeleton) * skeleton.get_bone_global_pose(bone)).affine_inverse()
		body.bones.append(skeleton.get_bone_name(bone))
		body.from.append((to_bone * (turn.inverse() * (capsule[0] as Vector3))).snappedf(0.001))
		body.to.append((to_bone * (turn.inverse() * (capsule[1] as Vector3))).snappedf(0.001))
		body.radii.append(snappedf(capsule[2], 0.001))
	return body


## [from, to, radius] of the capsule whose front follows the slice around `middle` best, or [] when there is no body
## there. Only the front matters: a melee target faces its attacker. The whole height of the slice counts, so the
## capsules of neighbouring slices close up and no blade slips between them.
func _slice_capsule(posed: PackedVector3Array, torso: PackedInt32Array, middle: float) -> Array:
	var half_height := height * 0.5 / SLICES
	var near := _triangles_between(posed, torso, middle - half_height, middle + half_height)
	var width := 0.0
	for index in near:
		width = maxf(width, absf(posed[index].x))
	var fronts := PackedVector3Array()
	var halves := PackedFloat32Array()
	var left := INF
	var right := -INF
	for row in ROWS:
		var y := lerpf(-half_height, half_height, (row + 0.5) / ROWS)
		var on_row := _triangles_between(posed, near, middle + y, middle + y)
		for column in COLUMNS + 1:
			var x := lerpf(-width, width, float(column) / COLUMNS)
			var back := INF
			var front := -INF
			for z in surface_depths(posed, on_row, x, middle + y):
				back = minf(back, z)
				front = maxf(front, z)
			if front - back > height * MIN_THICKNESS:
				fronts.append(Vector3(x, y, front))
				halves.append((front - back) * 0.5)
				left = minf(left, x)
				right = maxf(right, x)
	if fronts.is_empty():
		return []
	halves.sort()
	var half_depth := maxf(halves[halves.size() / 2], MIN_RADIUS)
	var center_x := (left + right) * 0.5
	var best := []
	var best_error := INF
	for radius_share in FIT_RADII:
		var radius := maxf(half_depth * radius_share, MIN_RADIUS)
		for width_share in FIT_WIDTHS:
			var half_length := (right - left) * 0.5 * width_share
			var fit := front_fit(fronts, center_x, half_length, radius, half_depth)
			if fit.y < best_error:
				best_error = fit.y
				best = [Vector3(center_x - half_length, middle, fit.x), Vector3(center_x + half_length, middle, fit.x), radius]
	return best


## How well a capsule lying across the body follows its front. `fronts`: points of the front surface, y from the
## capsule's height. Returns x = the depth of the axis that fits best, y = the mean error; a point the capsule doesn't
## cover counts as wrong by `miss`.
static func front_fit(fronts: PackedVector3Array, center_x: float, half_length: float, radius: float, miss: float) -> Vector2:
	var depths := PackedFloat32Array()
	for at in fronts:
		var beyond := Vector2(maxf(absf(at.x - center_x) - half_length, 0.0), at.y).length_squared()
		if beyond < radius * radius:
			depths.append(at.z - sqrt(radius * radius - beyond))
	if depths.is_empty():
		return Vector2(0.0, INF)
	depths.sort()
	var depth := depths[depths.size() / 2]
	var error := (fronts.size() - depths.size()) * miss
	for value in depths:
		error += absf(value - depth)
	return Vector2(depth, error / fronts.size())


## Where the line through (x, y) along Z crosses the mesh.
static func surface_depths(posed: PackedVector3Array, triangle_list: PackedInt32Array, x: float, y: float) -> PackedFloat32Array:
	var depths := PackedFloat32Array()
	for t in range(0, triangle_list.size(), 3):
		var a := posed[triangle_list[t]]
		var b := posed[triangle_list[t + 1]]
		var c := posed[triangle_list[t + 2]]
		var area := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
		if absf(area) < 0.0000001:
			continue
		var u := ((x - a.x) * (c.y - a.y) - (y - a.y) * (c.x - a.x)) / area
		var v := ((b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)) / area
		if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
			depths.append(a.z + u * (b.z - a.z) + v * (c.z - a.z))
	return depths


static func _triangles_between(posed: PackedVector3Array, triangle_list: PackedInt32Array, low: float, high: float) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for t in range(0, triangle_list.size(), 3):
		var a := posed[triangle_list[t]].y
		var b := posed[triangle_list[t + 1]].y
		var c := posed[triangle_list[t + 2]].y
		if minf(a, minf(b, c)) <= high and maxf(a, maxf(b, c)) >= low:
			kept.append_array([triangle_list[t], triangle_list[t + 1], triangle_list[t + 2]])
	return kept


## The skeleton bone that moves most of the slice's skin.
func _bone_of_slice(posed: PackedVector3Array, torso: PackedInt32Array, middle: float) -> int:
	var counts := {}
	var half := height * 0.5 / SLICES
	var best := _dominant[torso[0]]
	for index in torso:
		if absf(posed[index].y - middle) > half:
			continue
		var bind := _dominant[index]
		counts[bind] = counts.get(bind, 0) + 1
		if counts[bind] > counts.get(best, 0) or (counts[bind] == counts.get(best, 0) and bind < best):
			best = bind
	return _bind_bone(best)


## Distance from `point` to the nearest vertex of the body or a held weapon on the current pose.
func distance_to_model(point: Vector3) -> float:
	var nearest := INF
	for vertices: PackedVector3Array in weapon_vertices() + [body_vertices()]:
		for vertex in vertices:
			nearest = minf(nearest, vertex.distance_to(point))
	return nearest


func _read_meshes() -> void:
	var bounds := AABB()
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if instance.get_parent() is BoneAttachment3D:
			_props.append([instance, skeleton.find_bone((instance.get_parent() as BoneAttachment3D).bone_name)])
			continue
		if instance.skin == null:
			continue
		_read_skinned(instance)
		bounds = _to_model(instance) * instance.get_aabb()
	height = bounds.size.y


## Unit models have one skinned mesh (docs/art/unit-models.md); its surfaces are joined.
func _read_skinned(instance: MeshInstance3D) -> void:
	_skin = instance.skin
	for i in _skin.get_bind_count():
		_binds.append(_skin.get_bind_pose(i))
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var first := _vertices.size()
		_vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		_bones.append_array(arrays[Mesh.ARRAY_BONES])
		_weights.append_array(arrays[Mesh.ARRAY_WEIGHTS])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			_triangles.append(first + index)
	_influences = _bones.size() / _vertices.size()
	for v in _vertices.size():
		var heaviest := v * _influences
		for k in range(v * _influences, (v + 1) * _influences):
			if _weights[k] > _weights[heaviest]:
				heaviest = k
		_dominant.append(_bones[heaviest])


## The skeleton bone a skin bind moves (named skins refer to it by name).
func _bind_bone(bind: int) -> int:
	var bone_name := _skin.get_bind_name(bind)
	return skeleton.find_bone(bone_name) if bone_name != &"" else _skin.get_bind_bone(bind)


func _to_model(node: Node3D) -> Transform3D:
	return model.global_transform.affine_inverse() * node.global_transform
