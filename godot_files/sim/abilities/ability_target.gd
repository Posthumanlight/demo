class_name AbilityTarget
extends RefCounted
## What an active ability is aimed at (docs/design/abilities.md §5): a unit (by id) or a cell. A plain value,
## JSON-safe via to_dict / from_dict: `{"unit": id}` or `{"cell": [x, y]}`.
## The cell constructor is `at_cell` because GDScript forbids a function and a variable both named `cell`.

## Unit id meaning "not a unit target" (unit ids start at 1).
const NO_UNIT := 0

var unit_id: int = NO_UNIT
var cell := Vector2i.ZERO
var _is_unit := false


static func unit(id: int) -> AbilityTarget:
	var t := AbilityTarget.new()
	t.unit_id = id
	t._is_unit = true
	return t


static func at_cell(c: Vector2i) -> AbilityTarget:
	var t := AbilityTarget.new()
	t.cell = c
	return t


func is_unit() -> bool:
	return _is_unit


func to_dict() -> Dictionary:
	if _is_unit:
		return {"unit": unit_id}
	return {"cell": SimCodec.encode_cell(cell)}


## Decodes `to_dict` output (numbers may come back from JSON as floats). Returns null for malformed data.
static func from_dict(d: Dictionary) -> AbilityTarget:
	if d.has("unit"):
		return unit(int(d["unit"]))
	if d.has("cell") and d["cell"] is Array and (d["cell"] as Array).size() == 2:
		return at_cell(SimCodec.decode_cell(d["cell"]))
	return null


func _to_string() -> String:
	return "unit %d" % unit_id if _is_unit else "cell %s" % cell
