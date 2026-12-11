class_name TagSet
extends RefCounted
## A plain tag carrier (has_tag) over a fixed list, e.g. the `ability` role of an event that only carries
## its ability's tags.

var _tags: Dictionary[StringName, bool] = {}


func _init(tags: Array[StringName] = []) -> void:
	for tag in tags:
		_tags[tag] = true


func has_tag(tag: StringName) -> bool:
	return _tags.has(tag)
