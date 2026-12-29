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
## Every unit type a guard can be made of, and what they are worth (the text of UnitPowerTable's file).
var units: Array[UnitDef] = []
var unit_power_json := ""
var guard_armies: GuardArmyDef
## What the units are compiled against.
var battle_rules: RulesData


## Loads every file under `root` (folders terrain, resources, objects, themes, contents, heroes; worldgen_tuning.tres,
## match_start.tres and guard_armies.tres), plus the shipped unit types and their powers.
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
	out.guard_armies = load(root + "guard_armies.tres")
	_load_into(out.units, ContentIndex.UNITS_ROOT)
	out.unit_power_json = FileAccess.get_file_as_string(UnitPowerTable.PATH)
	out.battle_rules = RulesData.load_default()
	return out


static func _load_into(list: Array, folder: String) -> void:
	for path in ContentIndex.files(folder):
		list.append(load(path))
