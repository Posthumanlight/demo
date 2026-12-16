class_name MapGenPreset
extends Resource
## A map generator recipe (procedural-battle-maps.md §3, §8). Data only; MapGenerator reads it.

enum Symmetry { POINT, MIRROR }

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Allowed MapSizeClass values.
@export var size_classes: Array[int] = []
@export var symmetry: Symmetry = Symmetry.POINT
## Raised to at least max_footprint by the generator.
@export var deploy_depth := 2
@export var lanes: MapGenLanes
@export var chokes: MapGenChokes
@export var keep_open: Array[MapGenAreaRule] = []
@export var barriers: Array[MapGenAreaRule] = []
@export var objectives: Array[MapGenObjectiveSlot] = []
## TerrainRole -> percent of free cells; the rest is OPEN.
@export var fill_weights: Dictionary[int, int] = {}
@export var noise_lattice := 4
@export var smoothing_rounds := 1
@export var features: Array[MapGenFeature] = []
@export var constraints: MapGenConstraints
@export var max_repair_rounds := 4
@export var max_attempts := 8


var _default_lanes: MapGenLanes
var _default_chokes: MapGenChokes
var _default_constraints: MapGenConstraints


## A null sub-resource means "all defaults" (a preset lists only non-default values). Downstream code
## always goes through these accessors, never the raw fields.
func lanes_or_default() -> MapGenLanes:
	if lanes != null:
		return lanes
	if _default_lanes == null:
		_default_lanes = MapGenLanes.new()
	return _default_lanes


func chokes_or_default() -> MapGenChokes:
	if chokes != null:
		return chokes
	if _default_chokes == null:
		_default_chokes = MapGenChokes.new()
	return _default_chokes


func constraints_or_default() -> MapGenConstraints:
	if constraints != null:
		return constraints
	if _default_constraints == null:
		_default_constraints = MapGenConstraints.new()
	return _default_constraints


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if size_classes.is_empty():
		errors.append("size_classes is empty (preset '%s')" % id)
	for cls in size_classes:
		if not MapSizeClass.is_valid(cls):
			errors.append("preset '%s' has unknown size class %d" % [id, cls])
	if deploy_depth < 1:
		errors.append("deploy_depth must be at least 1")
	_prefixed(errors, "lanes", lanes)
	_prefixed(errors, "chokes", chokes)
	_prefixed(errors, "constraints", constraints)
	for i in keep_open.size():
		_prefixed(errors, "keep_open[%d]" % i, keep_open[i])
	for i in barriers.size():
		_prefixed(errors, "barriers[%d]" % i, barriers[i])
	var never_lanes := lanes_or_default().count.y == 0
	for i in objectives.size():
		_prefixed(errors, "objectives[%d]" % i, objectives[i])
		if never_lanes and objectives[i] != null and objectives[i].on_lane:
			errors.append("objectives[%d]: an on_lane slot needs lanes, but lanes.count.y is 0" % i)
	for i in features.size():
		_prefixed(errors, "features[%d]" % i, features[i])
	_validate_fill_weights(errors)
	if noise_lattice < 1:
		errors.append("noise_lattice must be at least 1")
	if smoothing_rounds < 0:
		errors.append("smoothing_rounds must be >= 0")
	if max_repair_rounds < 0:
		errors.append("max_repair_rounds must be >= 0")
	if max_attempts < 1:
		errors.append("max_attempts must be at least 1")
	return errors


func _validate_fill_weights(errors: PackedStringArray) -> void:
	var sum := 0
	var keys := fill_weights.keys()
	keys.sort()
	for k in keys:
		if k < TerrainRole.OPEN or k > TerrainRole.WATER:
			errors.append("fill_weights key %d is not a TerrainRole" % k)
		var w: int = fill_weights[k]
		if w < 0 or w > 100:
			errors.append("fill_weights[%d] must be 0..100 (got %d)" % [k, w])
		sum += w
	if sum > 100:
		errors.append("fill_weights sum to %d, more than 100" % sum)


## Appends `res`'s errors with a path prefix; a null sub-resource is skipped (defaults apply).
static func _prefixed(errors: PackedStringArray, label: String, res: Resource) -> void:
	if res == null:
		return
	for e in res.call("validate"):
		errors.append("%s: %s" % [label, e])
