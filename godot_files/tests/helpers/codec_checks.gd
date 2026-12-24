class_name CodecChecks
extends RefCounted
## Checks that a codec knows a whole family of serialized types (test-only).


## Every direct subclass of `base` in the project that `codec` can't decode, with the reason. The first entry says so when
## the family has no members at all.
static func missing(base: StringName, codec: SimTypeCodec) -> Array[String]:
	var out: Array[String] = []
	var found := 0
	for info in ProjectSettings.get_global_class_list():
		if info["base"] != base:
			continue
		found += 1
		var constants: Dictionary = load(info["path"]).get_script_constant_map()
		if not constants.has("TYPE"):
			out.append("%s must define TYPE" % info["class"])
		elif not codec.has(constants["TYPE"]):
			out.append("%s is not registered in the codec" % info["class"])
	if found == 0:
		out.append("no subclasses of %s found" % base)
	return out


static func json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))
