class_name SimTypeCodec
extends RefCounted
## Restores serialized sim objects (events, orders) from their `to_dict()` form by their "type" field.
## One instance per family; each concrete type registers its decoder once
## (BattleEventCodec / BattleOrderCodec). Unknown types and version mismatches are errors, not crashes.

var _version: int
var _decoders: Dictionary[StringName, Callable] = {}
## Optional Callable(decoded_object, Dictionary) run after every decoder: restores fields shared by the
## whole family (e.g. the BattleEvent envelope: cause, depth).
var _finish := Callable()


## `version`: the family's serialization version (e.g. BattleEvent.VERSION); other versions are rejected.
func _init(version: int) -> void:
	_version = version


## decoder: Callable(Dictionary) -> the decoded object.
func register(type: StringName, decoder: Callable) -> SimTypeCodec:
	_decoders[type] = decoder
	return self


## finisher: Callable(decoded_object, Dictionary), run after every type's decoder.
func with_finisher(finisher: Callable) -> SimTypeCodec:
	_finish = finisher
	return self


func has(type: StringName) -> bool:
	return _decoders.has(type)


## SimResult with the decoded object.
func decode(data: Dictionary) -> SimResult:
	var type := StringName(str(data.get("type", "")))
	if not has(type):
		return SimResult.fail(PackedStringArray(["unknown type '%s'" % type]))
	var version := int(data.get("v", -1))
	if version != _version:
		return SimResult.fail(PackedStringArray(["'%s' has version %d, expected %d" % [type, version, _version]]))
	var decoded: Variant = _decoders[type].call(data)
	if _finish.is_valid():
		_finish.call(decoded, data)
	return SimResult.ok(decoded)


## SimResult with an Array of decoded objects, in order; fails on the first bad entry.
func decode_all(items: Array) -> SimResult:
	var out := []
	for i in items.size():
		var r := decode(items[i])
		if not r.is_ok():
			return SimResult.fail(PackedStringArray(["item %d: %s" % [i, r.errors[0]]]))
		out.append(r.value)
	return SimResult.ok(out)
