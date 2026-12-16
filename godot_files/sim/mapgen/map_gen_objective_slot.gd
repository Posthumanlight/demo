class_name MapGenObjectiveSlot
extends Resource
## Where the generator puts objective sites (procedural-battle-maps.md §5.2): a region described relative to the
## armies, in which SitePlacer picks `count` tiles from the seed. Every pick comes with its mirror twin.
## Fixed spots are degenerate ranges: the centre is depth 1000 / lateral 500.

## Picks per slot (per lane when `on_lane`), a range.
@export var count := Vector2i(1, 1)
## Per mille from the own deploy edge (0) to the centre column (1000), min and max.
@export var depth := Vector2i(1000, 1000)
## Per mille across the map, top (0) to bottom (1000), min and max. Ignored when `on_lane`.
@export var lateral := Vector2i(500, 500)
## Candidates are only the path cells of a lane (inside the depth range). LaneStep places these slots.
@export var on_lane := false
@export var role: StringName = &"objective"


static func create(p_count: Vector2i, p_depth: Vector2i, p_lateral: Vector2i, p_on_lane: bool = false,
		p_role: StringName = &"objective") -> MapGenObjectiveSlot:
	var s := MapGenObjectiveSlot.new()
	s.count = p_count
	s.depth = p_depth
	s.lateral = p_lateral
	s.on_lane = p_on_lane
	s.role = p_role
	return s


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if role == &"":
		errors.append("objective slot has an empty role")
	if count.x < 0 or count.x > count.y:
		errors.append("objective slot count %s must satisfy 0 <= min <= max" % count)
	_check_permille(errors, "depth", depth)
	_check_permille(errors, "lateral", lateral)
	return errors


static func _check_permille(errors: PackedStringArray, label: String, range_: Vector2i) -> void:
	if range_.x < 0 or range_.y > 1000 or range_.x > range_.y:
		errors.append("objective slot %s %s must satisfy 0 <= min <= max <= 1000" % [label, range_])
