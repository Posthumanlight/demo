class_name ValueTrace
extends RefCounted
## An ordered record of how a value was computed (stat pipeline, damage pipeline, hooks). Optional sink:
## code that computes passes a ValueTrace or null, and only records when it is given one.

var entries: Array[TraceEntry] = []


func add(step: StringName, stat: StringName, source: StringName, value: int, before: int, after: int) -> void:
	entries.append(TraceEntry.new(step, stat, source, value, before, after))


func size() -> int:
	return entries.size()


## Entries whose source is `source` (e.g. everything an ability contributed).
func from_source(source: StringName) -> Array[TraceEntry]:
	var out: Array[TraceEntry] = []
	for e in entries:
		if e.source == source:
			out.append(e)
	return out


func to_array() -> Array:
	var out := []
	for e in entries:
		out.append(e.to_dict())
	return out


static func from_array(data: Array) -> ValueTrace:
	var t := ValueTrace.new()
	for d: Dictionary in data:
		t.entries.append(TraceEntry.from_dict(d))
	return t
