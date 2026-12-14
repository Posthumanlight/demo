class_name SideRelations
extends RefCounted
## Friend/foe relations between N sides (docs/design/combat-map.md §5).
## Never assumes two sides: rules ask is_friendly / is_hostile.

const NO_ALLIANCE := -1

var _sides := PackedInt32Array()
var _alliance_of: Dictionary[int, int] = {}


func _init(sides: PackedInt32Array, alliances: Array[PackedInt32Array] = []) -> void:
	_sides = sides.duplicate()
	_sides.sort()
	for i in alliances.size():
		for side in alliances[i]:
			_alliance_of[side] = i


## Returns errors for alliance groups that would make relations ambiguous.
static func validate_alliances(alliances: Array[PackedInt32Array]) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary[int, bool] = {}
	for group in alliances:
		for side in group:
			if seen.has(side):
				errors.append("side %d is in more than one alliance" % side)
			seen[side] = true
	return errors


func side_ids() -> PackedInt32Array:
	return _sides.duplicate()


## The sorted sides of `side`'s alliance, itself included (a singleton for a side in no alliance).
func alliance_sides(side: int) -> PackedInt32Array:
	var out := PackedInt32Array([side])
	var group: int = _alliance_of.get(side, NO_ALLIANCE)
	if group != NO_ALLIANCE:
		for other in _sides:
			if other != side and _alliance_of.get(other, NO_ALLIANCE) == group:
				out.append(other)
	out.sort()
	return out


## Every alliance as a sorted group of sides; a side in no alliance is a group of its own. Ordered by each
## group's smallest side.
func alliances() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var seen: Dictionary[int, bool] = {}
	for side in _sides:  # ascending, so groups come out ordered by smallest side
		if seen.has(side):
			continue
		var group := alliance_sides(side)
		for member in group:
			seen[member] = true
		out.append(group)
	return out


func is_friendly(a: int, b: int) -> bool:
	if a == b:
		return true
	var alliance_a: int = _alliance_of.get(a, NO_ALLIANCE)
	return alliance_a != NO_ALLIANCE and alliance_a == _alliance_of.get(b, NO_ALLIANCE)


func is_hostile(a: int, b: int) -> bool:
	return not is_friendly(a, b)
