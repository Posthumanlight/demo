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


## A unit with a footprint of `size` x `size` tiles. There is no shipped one of 3x3, so that is a made-up one.
static func unit_of_size(size: int) -> UnitDef:
	match size:
		1:
			return unit_def(&"magi_noviate")
		2:
			return unit_def(&"katafractes")
	return UnitDef.create(&"colossus", {StatIds.HP: 200, StatIds.MOVEMENT: 3, StatIds.SIZE: size})
