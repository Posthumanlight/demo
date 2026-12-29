class_name UnitPowerTable
extends RefCounted
## What one creature of each unit type is worth: data/units/unit_power.json, balanced by hand (docs/strategic design/neutrals.md
## §2). Nothing derives it from the stats while the game runs; tools/unit_power.gd fills in starting values for new units.

const PATH := "res://data/units/unit_power.json"
const VERSION := 1
const MAX_POWER := 100000

var _power: Dictionary[StringName, int] = {}


## SimResult with the table; every mistake is reported with the unit's id.
static func parse(text: String) -> SimResult:
	var parsed := JsonReader.parse(text)
	if not parsed.is_ok():
		return SimResult.fail(_labelled(parsed.errors))
	var reader: JsonReader = parsed.value
	reader.int_field("version", VERSION, VERSION)
	var entries := reader.dict_field("power")
	reader.finish()
	var units := JsonReader.of(entries)
	var table := new()
	for id: String in entries:
		table._power[StringName(id)] = units.int_field(id, 1, MAX_POWER)
	var errors := reader.errors()
	errors.append_array(units.errors())
	errors.append_array(_repeated(text))
	return SimResult.ok(table) if errors.is_empty() else SimResult.fail(_labelled(errors))


## 0 for a unit that isn't listed.
func power_of(id: StringName) -> int:
	return _power.get(id, 0)


## Every listed id, sorted.
func ids() -> Array[StringName]:
	var out: Array[StringName] = _power.keys()
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The table must list exactly these units.
func validate(unit_ids: Array[StringName]) -> PackedStringArray:
	var errors := PackedStringArray()
	for id in unit_ids:
		if not _power.has(id):
			errors.append("'%s' has no power (run tools/unit_power.gd)" % id)
	for id in ids():
		if not unit_ids.has(id):
			errors.append("unknown unit '%s'" % id)
	return _labelled(errors)


## JSON quietly keeps the last of two equal keys, and the other number would be lost.
static func _repeated(text: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary[String, int] = {}
	for found in RegEx.create_from_string("\"([^\"]*)\"\\s*:").search_all(text):
		var key := found.get_string(1)
		seen[key] = seen.get(key, 0) + 1
		if seen[key] == 2:
			errors.append("'%s' is listed twice" % key)
	return errors


static func _labelled(errors: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for error in errors:
		out.append("unit power: %s" % error)
	return out
