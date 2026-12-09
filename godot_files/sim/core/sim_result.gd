class_name SimResult
extends RefCounted
## Outcome of a build/load/parse operation: a value or a list of human-readable errors.
## Expected failures are reported here instead of push_error (which is reserved for programming errors).

var value: Variant = null
var errors := PackedStringArray()


static func ok(p_value: Variant) -> SimResult:
	var r := SimResult.new()
	r.value = p_value
	return r


static func fail(p_errors: PackedStringArray) -> SimResult:
	var r := SimResult.new()
	r.errors = p_errors
	return r


func is_ok() -> bool:
	return errors.is_empty()
