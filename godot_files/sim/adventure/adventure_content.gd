class_name AdventureContent
extends RefCounted
## The raw adventure content files, as loaded. AdventureRules checks and indexes them.

var terrains: Array[AdventureTerrainDef] = []
var resources: Array[GameResourceDef] = []
var objects: Array[MapObjectDef] = []
var themes: Array[RegionThemeDef] = []
var contents: Array[RegionContentDef] = []
var tuning: WorldGenTuning
## Unit types that guards may name.
var unit_ids: Array[StringName] = []


## Loads every file under `root` (folders terrain, resources, objects, themes, contents and worldgen_tuning.tres), plus
## the ids of the shipped unit types.
static func load_from(root: String) -> AdventureContent:
	var out := new()
	_load_into(out.terrains, root + "terrain")
	_load_into(out.resources, root + "resources")
	_load_into(out.objects, root + "objects")
	_load_into(out.themes, root + "themes")
	_load_into(out.contents, root + "contents")
	out.tuning = load(root + "worldgen_tuning.tres")
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		out.unit_ids.append(StringName(path.get_file().get_basename()))
	return out


static func _load_into(list: Array, folder: String) -> void:
	for path in ContentIndex.files(folder):
		list.append(load(path))
