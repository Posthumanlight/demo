class_name CodecChecks
extends RefCounted
## Checks that a codec knows a whole family of serialized types (test-only).


## Every member of the family under `base` that `codec` can't decode, with the reason. The first entry says so when the family has
## no members at all. Classes that others extend are only bases (SiteOrder).
static func missing(base: StringName, codec: SimTypeCodec) -> Array[String]:
	var out: Array[String] = []
	var found := 0
	for info in members(base):
		found += 1
		var constants: Dictionary = load(info["path"]).get_script_constant_map()
		if not constants.has("TYPE"):
			out.append("%s must define TYPE" % info["class"])
		elif not codec.has(constants["TYPE"]):
			out.append("%s is not registered in the codec" % info["class"])
	if found == 0:
		out.append("no subclasses of %s found" % base)
	return out


## The classes below `base`, at any depth, that no other class extends: entries of ProjectSettings.get_global_class_list().
static func members(base: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for info in ProjectSettings.get_global_class_list():
		if info["base"] != base:
			continue
		var below := members(info["class"])
		if below.is_empty():
			out.append(info)
		else:
			out.append_array(below)
	return out


static func json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))
