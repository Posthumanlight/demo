class_name UnitNumberTable
extends RefCounted
## A whole number for every unit type, read from a JSON file that is balanced by hand: {"version": 1, "<key>": {"<unit id>": 12}}.
## Strict: the file must list every shipped unit once and nothing else. One subclass per file says what the numbers mean.
## tools/unit_power.gd fills in starting values for new units.

const VERSION := 1
const MAX_NUMBER := 100000

## The JSON field that holds the numbers.
var key: String
## One of them in words ("power").
var noun: String

## Names the table in messages.
var _label: String
var _numbers: Dictionary[StringName, int] = {}


func _init(p_key: String, p_noun: String, p_label: String) -> void:
	key = p_key
	noun = p_noun
	_label = p_label


## 0 for a unit that isn't listed.
func number_of(id: StringName) -> int:
	return _numbers.get(id, 0)


## Every listed id, sorted.
func ids() -> Array[StringName]:
	var out: Array[StringName] = _numbers.keys()
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The table must list exactly these units.
func validate(unit_ids: Array[StringName]) -> PackedStringArray:
	var errors := PackedStringArray()
	for id in unit_ids:
		if not _numbers.has(id):
			errors.append("'%s' has no %s (run tools/unit_power.gd)" % [id, noun])
	for id in ids():
		if not unit_ids.has(id):
			errors.append("unknown unit '%s'" % id)
	return _labelled(errors)


## Fills the table. SimResult with it; every mistake is reported with the unit's id.
func read(text: String) -> SimResult:
	var parsed := JsonReader.parse(text)
	if not parsed.is_ok():
		return SimResult.fail(_labelled(parsed.errors))
	var reader: JsonReader = parsed.value
	reader.int_field("version", VERSION, VERSION)
	var entries := reader.dict_field(key)
	reader.finish()
	var units := JsonReader.of(entries)
	for id: String in entries:
		_numbers[StringName(id)] = units.int_field(id, 1, MAX_NUMBER)
	var errors := reader.errors()
	errors.append_array(units.errors())
	errors.append_array(_repeated(text))
	return SimResult.ok(self) if errors.is_empty() else SimResult.fail(_labelled(errors))


## The file's content for these numbers, a unit per line, sorted.
func to_text(numbers: Dictionary[StringName, int]) -> String:
	var names := numbers.keys().map(func(id: StringName) -> String: return String(id))
	names.sort()
	var lines := names.map(func(id: String) -> String: return "\t\t\"%s\": %d" % [id, numbers[StringName(id)]])
	return "{\n\t\"version\": %d,\n\t\"%s\": {\n%s\n\t}\n}\n" % [VERSION, key, ",\n".join(lines)]


## JSON quietly keeps the last of two equal keys, and the other number would be lost.
static func _repeated(text: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary[String, int] = {}
	for found in RegEx.create_from_string("\"([^\"]*)\"\\s*:").search_all(text):
		var name := found.get_string(1)
		seen[name] = seen.get(name, 0) + 1
		if seen[name] == 2:
			errors.append("'%s' is listed twice" % name)
	return errors


func _labelled(errors: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for error in errors:
		out.append("%s: %s" % [_label, error])
	return out
