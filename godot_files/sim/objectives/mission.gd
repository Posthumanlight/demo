class_name Mission
extends RefCounted
## One objective a side is working on (its primary, or a secondary in its hand).
## `params` holds JSON-safe values only (String / int); StringName params are stored as String.

var id: int = 0
var def_id: StringName
var side: int = 0
var params: Dictionary = {}


func to_dict() -> Dictionary:
	return {"id": id, "def": String(def_id), "side": side, "params": params.duplicate(true)}


static func from_dict(d: Dictionary) -> Mission:
	var m := new()
	m.id = int(d.get("id", 0))
	m.def_id = StringName(String(d.get("def", "")))
	m.side = int(d.get("side", 0))
	var p: Dictionary = d.get("params", {})
	for key: String in p:
		var v: Variant = p[key]
		m.params[key] = int(v) if v is float else v
	return m
