class_name AdventureContent
extends RefCounted
## The raw adventure content files, as loaded. AdventureRules checks and indexes them.

var terrains: Array[AdventureTerrainDef] = []
var resources: Array[GameResourceDef] = []
var objects: Array[MapObjectDef] = []
var themes: Array[RegionThemeDef] = []
var contents: Array[RegionContentDef] = []
var heroes: Array[HeroDef] = []
var tuning: WorldGenTuning
var match_start: MatchStartDef
## Unit types that guards may name.
var unit_ids: Array[StringName] = []


## Loads every file under `root` (folders terrain, resources, objects, themes, contents, heroes; worldgen_tuning.tres and
## match_start.tres), plus the ids of the shipped unit types.
static func load_from(root: String) -> AdventureContent:
	var out := new()
	_load_into(out.terrains, root + "terrain")
	_load_into(out.resources, root + "resources")
	_load_into(out.objects, root + "objects")
	_load_into(out.themes, root + "themes")
	_load_into(out.contents, root + "contents")
	_load_into(out.heroes, root + "heroes")
	out.tuning = load(root + "worldgen_tuning.tres")
	out.match_start = load(root + "match_start.tres")
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		out.unit_ids.append(StringName(path.get_file().get_basename()))
	return out


static func _load_into(list: Array, folder: String) -> void:
	for path in ContentIndex.files(folder):
		list.append(load(path))
