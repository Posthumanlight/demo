class_name JsonReader
extends RefCounted
## Strict reading of hand-written JSON (map templates): every field is checked for type and range, and every mistake
## is reported with its place in the file ("regions[2].at: expected 2 integers from 0 to 100"). Reading goes on after
## a mistake, so one pass finds them all. JSON numbers arrive as floats; only whole ones count as integers.
##
## One reader per JSON object. Child readers (`objects`) share the root's error list. Call `finish()` after reading an
## object's fields: it reports keys nobody asked for (typos).

const MISSING := "missing"

var _data: Dictionary
## Place of this object in the file ("" = the root, "regions[2]").
var _path: String
var _read: Dictionary[String, bool] = {}
## Shared by reference between the root and all child readers (a PackedStringArray would be copied).
var _errors: Array[String]


func _init(data: Dictionary, path: String, shared_errors: Array[String]) -> void:
	_data = data
	_path = path
	_errors = shared_errors


## SimResult with the root reader. Fails on malformed JSON (with its line) or when the root is not an object.
static func parse(text: String) -> SimResult:
	var json := JSON.new()
	if json.parse(text) != OK:
		return SimResult.fail(PackedStringArray(["not valid JSON, line %d: %s"
				% [json.get_error_line() + 1, json.get_error_message()]]))
	if not json.data is Dictionary:
		return SimResult.fail(PackedStringArray(["expected an object at the top level"]))
	var shared: Array[String] = []
	return SimResult.ok(new(json.data, "", shared))


func errors() -> PackedStringArray:
	return PackedStringArray(_errors)


## A non-empty text; `default` (any text, may be empty) is returned when the key is absent.
func string_field(key: String, default: Variant = null) -> String:
	if not _has(key, default):
		return "" if default == null else String(default)
	var value: Variant = _data[key]
	if not value is String or ((value as String).is_empty() and default == null):
		_fail(key, "expected a non-empty text")
		return ""
	return value


## An integer in min..max; `default` is returned as is when the key is absent.
func int_field(key: String, min_value: int, max_value: int, default: Variant = null) -> int:
	if not _has(key, default):
		return min_value if default == null else int(default)
	if not _is_int(_data[key], min_value, max_value):
		_fail(key, "expected an integer from %d to %d" % [min_value, max_value])
		return min_value
	return int(_data[key])


## A number n (gives (n, n)) or a pair [min, max] with min <= max, both within the limits.
func range_field(key: String, min_value: int, max_value: int) -> Vector2i:
	if not _has(key, null):
		return Vector2i(min_value, min_value)
	var value: Variant = _data[key]
	if _is_int(value, min_value, max_value):
		return Vector2i(int(value), int(value))
	if _is_int_pair(value, min_value, max_value) and int(value[0]) <= int(value[1]):
		return Vector2i(int(value[0]), int(value[1]))
	_fail(key, "expected an integer or [min, max] from %d to %d" % [min_value, max_value])
	return Vector2i(min_value, min_value)


## A pair [x, y] of integers within the limits.
func point_field(key: String, min_value: int, max_value: int) -> Vector2i:
	if not _has(key, null):
		return Vector2i(min_value, min_value)
	var value: Variant = _data[key]
	if not _is_int_pair(value, min_value, max_value):
		_fail(key, "expected 2 integers from %d to %d" % [min_value, max_value])
		return Vector2i(min_value, min_value)
	return Vector2i(int(value[0]), int(value[1]))


## A list of objects, one reader each, in file order.
func objects(key: String) -> Array[JsonReader]:
	var out: Array[JsonReader] = []
	if not _has(key, null):
		return out
	if not _data[key] is Array:
		_fail(key, "expected a list")
		return out
	var items: Array = _data[key]
	for i in items.size():
		var place := "%s[%d]" % [_place(key), i]
		if items[i] is Dictionary:
			out.append(get_script().new(items[i], place, _errors))
		else:
			_errors.append("%s: expected an object" % place)
	return out


## Reports every key that no field method asked for.
func finish() -> void:
	for key: String in _data:
		if not _read.has(key):
			_errors.append(("" if _path.is_empty() else _path + ": ") + "unknown key '%s'" % key)


## Marks the key as read; false when it is absent (an error unless there is a default).
func _has(key: String, default: Variant) -> bool:
	_read[key] = true
	if _data.has(key):
		return true
	if default == null:
		_fail(key, MISSING)
	return false


func _place(key: String) -> String:
	return key if _path.is_empty() else "%s.%s" % [_path, key]


func _fail(key: String, message: String) -> void:
	_errors.append("%s: %s" % [_place(key), message])


static func _is_int(value: Variant, min_value: int, max_value: int) -> bool:
	if not (value is float or value is int):
		return false
	return value == floorf(value) and value >= min_value and value <= max_value


static func _is_int_pair(value: Variant, min_value: int, max_value: int) -> bool:
	return value is Array and (value as Array).size() == 2 \
			and _is_int(value[0], min_value, max_value) and _is_int(value[1], min_value, max_value)
