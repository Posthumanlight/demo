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
	return SimResult.ok(of(json.data))


## Root reader of an already parsed object.
static func of(data: Dictionary) -> JsonReader:
	var shared: Array[String] = []
	return new(data, "", shared)


func errors() -> PackedStringArray:
	return PackedStringArray(_errors)


## A non-empty text; `default` (any text, may be empty) is returned when the key is absent.
func string_field(key: String, default: Variant = null) -> String:
	if not _has(key, default):
		return "" if default == null else String(default)
	var value: Variant = _data[key]
	if not value is String or ((value as String).is_empty() and default == null):
		fail(key, "expected a non-empty text")
		return ""
	return value


## An integer in min..max; `default` is returned as is when the key is absent.
func int_field(key: String, min_value: int, max_value: int, default: Variant = null) -> int:
	if not _has(key, default):
		return min_value if default == null else int(default)
	if not _is_int(_data[key], min_value, max_value):
		fail(key, "expected an integer from %d to %d" % [min_value, max_value])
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
	fail(key, "expected an integer or [min, max] from %d to %d" % [min_value, max_value])
	return Vector2i(min_value, min_value)


## A pair [x, y] of integers within the limits.
func point_field(key: String, min_value: int, max_value: int) -> Vector2i:
	if not _has(key, null):
		return Vector2i(min_value, min_value)
	var value: Variant = _data[key]
	if not _is_int_pair(value, min_value, max_value):
		fail(key, "expected 2 integers from %d to %d" % [min_value, max_value])
		return Vector2i(min_value, min_value)
	return Vector2i(int(value[0]), int(value[1]))


## A 64-bit integer written as text, because JSON numbers lose precision above 2^53.
func int64_field(key: String) -> int:
	if not _has(key, null):
		return 0
	if not is_int64_text(_data[key]):
		fail(key, "expected a 64-bit integer as text")
		return 0
	return (_data[key] as String).to_int()


## A pair [x, y] inside a grid of `size`.
func cell_field(key: String, size: Vector2i) -> Vector2i:
	if not _has(key, null):
		return Vector2i.ZERO
	if not _is_cell(_data[key], size):
		fail(key, "expected a point inside %dx%d" % [size.x, size.y])
		return Vector2i.ZERO
	return SimCodec.decode_cell(_data[key])


## A list of pairs [x, y] inside a grid of `size`; empty if any of them is wrong.
func cells_field(key: String, size: Vector2i) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	if not _has(key, null):
		return none
	if not _is_list(_data[key], _is_cell.bind(size)):
		fail(key, "expected a list of points inside %dx%d" % [size.x, size.y])
		return none
	return SimCodec.decode_path(_data[key])


## A list of integers in min..max; empty if any of them is wrong.
func ints_field(key: String, min_value: int, max_value: int) -> PackedInt32Array:
	if not _has(key, null):
		return PackedInt32Array()
	if not _is_list(_data[key], _is_int.bind(min_value, max_value)):
		fail(key, "expected a list of integers from %d to %d" % [min_value, max_value])
		return PackedInt32Array()
	return PackedInt32Array(_data[key])


## A list of non-empty texts; empty if any of them is wrong.
func texts_field(key: String) -> PackedStringArray:
	if not _has(key, null):
		return PackedStringArray()
	if not _is_list(_data[key], func(item: Variant) -> bool: return item is String and item != ""):
		fail(key, "expected a list of non-empty texts")
		return PackedStringArray()
	return PackedStringArray(_data[key])


## A list of objects, one reader each, in file order.
func objects(key: String) -> Array[JsonReader]:
	var out: Array[JsonReader] = []
	if not _has(key, null):
		return out
	if not _data[key] is Array:
		fail(key, "expected a list")
		return out
	var items: Array = _data[key]
	for i in items.size():
		var place := "%s[%d]" % [_place(key), i]
		if items[i] is Dictionary:
			out.append(get_script().new(items[i], place, _errors))
		else:
			_errors.append("%s: expected an object" % place)
	return out


## An object as it is, for a reader of its own; empty if it is none.
func dict_field(key: String) -> Dictionary:
	if not _has(key, null):
		return {}
	if not _data[key] is Dictionary:
		fail(key, "expected an object")
		return {}
	return _data[key]


## A list of serialized orders or events, decoded; empty if one of them can't be.
func decoded_field(key: String, codec: SimTypeCodec) -> Array:
	if not _has(key, null):
		return []
	if not _is_list(_data[key], func(item: Variant) -> bool: return item is Dictionary):
		fail(key, "expected a list of objects")
		return []
	var decoded := codec.decode_all(_data[key])
	if not decoded.is_ok():
		fail(key, decoded.errors[0])
		return []
	return decoded.value


## Reports every key that no field method asked for.
func finish() -> void:
	for key: String in _data:
		if not _read.has(key):
			_errors.append(("" if _path.is_empty() else _path + ": ") + "unknown key '%s'" % key)


## Reports a mistake in one field; for checks that need more than this class knows.
func fail(key: String, message: String) -> void:
	_errors.append("%s: %s" % [_place(key), message])


## Marks the key as read; false when it is absent (an error unless there is a default).
func _has(key: String, default: Variant) -> bool:
	_read[key] = true
	if _data.has(key):
		return true
	if default == null:
		fail(key, MISSING)
	return false


func _place(key: String) -> String:
	return key if _path.is_empty() else "%s.%s" % [_path, key]


static func _is_int(value: Variant, min_value: int, max_value: int) -> bool:
	if not (value is float or value is int):
		return false
	return value == floorf(value) and value >= min_value and value <= max_value


static func _is_int_pair(value: Variant, min_value: int, max_value: int) -> bool:
	return value is Array and (value as Array).size() == 2 \
			and _is_int(value[0], min_value, max_value) and _is_int(value[1], min_value, max_value)


static func _is_cell(value: Variant, size: Vector2i) -> bool:
	return _is_int_pair(value, 0, maxi(size.x, size.y) - 1) and int(value[0]) < size.x and int(value[1]) < size.y


static func _is_list(value: Variant, is_valid: Callable) -> bool:
	return value is Array and (value as Array).all(is_valid)


## Whether `value` is text with a whole number that fits in 64 bits (`to_int` reports an engine error for others).
static func is_int64_text(value: Variant) -> bool:
	if not value is String or not (value as String).is_valid_int():
		return false
	var text: String = value
	var digits := text.trim_prefix("-").trim_prefix("+")
	var limit := "9223372036854775808" if text.begins_with("-") else "9223372036854775807"
	return digits.length() < limit.length() or (digits.length() == limit.length() and digits <= limit)
