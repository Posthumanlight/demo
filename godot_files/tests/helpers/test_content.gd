class_name TestContent
extends RefCounted
## Shipped content by id for tests, so tests don't hard-code where a file lives (content is nested
## <faction>/<family>/<id>.tres and files move as families grow).


static func unit_def(id: StringName) -> UnitDef:
	var r := ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT)
	assert(r.is_ok(), str(r.errors))
	var paths: Dictionary = r.value
	assert(paths.has(id), "no unit '%s' under %s" % [id, ContentIndex.UNITS_ROOT])
	return load(paths[id])
