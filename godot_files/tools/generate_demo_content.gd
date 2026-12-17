extends SceneTree
## Generates the sandbox demo map and scenario (docs/design/combat-map.md §14).
## Run from the repo root:
##   godot --headless --path godot_files -s res://tools/generate_demo_content.gd
## Terrain and unit definitions (data/terrain, data/units/<faction>/<family>/) are hand-tuned and only referenced.
## Re-running overwrites the map and scenario with the same content.

const MAP_PATH := "res://data/maps/demo_battle_map.tres"
const SCENARIO_PATH := "res://data/scenarios/demo_sandbox.tres"

## Keep in sync with the diagram in docs/design/combat-map.md §14.
const DEMO_MAP: Array[String] = [
	"............^^^.",
	"..,,,.......^^^.",
	"..,,,.....~~....",
	"..........~~..w.",
	".....w....~~..w.",
	"WWW.WWWWW.~~..w.",
	"..........~~....",
	"..,,......~~,,..",
	"..,,......~~,,..",
	"..........~~....",
	"................",
	"................",
]

const TERRAIN_BY_CHAR := {
	".": "res://data/terrain/open.tres",
	",": "res://data/terrain/rough.tres",
	"~": "res://data/terrain/water.tres",
	"w": "res://data/terrain/low_wall.tres",
	"W": "res://data/terrain/high_wall.tres",
	"^": "res://data/terrain/forest.tres",
}

## [unit id, side, anchor, count]. Sides 1 and 2 are allied; side 3 is hostile to both.
const PLACEMENTS := [
	[&"trooper", 1, Vector2i(1, 8), 10],
	[&"walker", 1, Vector2i(5, 7), 2],
	[&"veteran_trooper", 2, Vector2i(4, 9), 6],
	[&"gunship", 2, Vector2i(1, 10), 1],
	[&"trooper", 3, Vector2i(6, 1), 12],
	[&"trooper", 3, Vector2i(8, 2), 8],
	[&"titan", 3, Vector2i(12, 6), 1],
	[&"magi_noviate", 1, Vector2i(0, 7), 6],  # last, so the earlier units keep their ids
]

## [commander id, side]. Side 3 has none, so it has no Tactics Points.
const COMMANDERS := [
	[&"field_commander", 1],
	[&"tactician", 2],
]

## [site id, display name, cell]. Keep in sync with docs/design/combat-map.md §14.
const SITES := [
	[&"A", "Site A", Vector2i(2, 3)],
	[&"B", "Site B", Vector2i(9, 6)],
	[&"C", "Site C", Vector2i(14, 10)],
]

## [side, objective id]. Objective defs live in data/objectives and are only referenced.
const PRIMARIES := [
	[1, &"take_sites"],
	[2, &"destroy_enemy"],
	[3, &"take_sites"],
]

const SECONDARY_POOL: Array[StringName] = [&"secure_site", &"hunt_type", &"hunt_tag"]
const HAND_SIZE := 2
const VP_CAP := 60
const ROUND_LIMIT := 8


func _init() -> void:
	var errors := _generate()
	if not errors.is_empty():
		for e in errors:
			printerr("generate_demo_content: ", e)
		quit(1)
		return
	print("generate_demo_content: wrote %s and %s" % [MAP_PATH, SCENARIO_PATH])
	quit(0)


func _generate() -> PackedStringArray:
	var legend: Dictionary[String, TerrainDef] = {}
	for ch: String in TERRAIN_BY_CHAR:
		legend[ch] = load(TERRAIN_BY_CHAR[ch])
	var parsed := AsciiMapParser.parse(PackedStringArray(DEMO_MAP), legend)
	if not parsed.is_ok():
		return parsed.errors
	var map: BattleMapDef = parsed.value
	var err := _save(map, MAP_PATH)
	if err != OK:
		return PackedStringArray(["saving map failed: %s" % error_string(err)])
	map.take_over_path(MAP_PATH)  # so the scenario references the map file instead of embedding a copy

	var units := ContentIndex.paths_by_stem(ContentIndex.UNITS_ROOT)  # units are nested by faction and family
	if not units.is_ok():
		return units.errors
	var unit_paths: Dictionary = units.value
	var placements: Array[UnitPlacement] = []
	for p: Array in PLACEMENTS:
		if not unit_paths.has(p[0]):
			return PackedStringArray(["no unit '%s' under %s" % [p[0], ContentIndex.UNITS_ROOT]])
		placements.append(UnitPlacement.create(load(unit_paths[p[0]]), p[1], p[2], p[3]))
	var commanders: Array[CommanderPlacement] = []
	for c: Array in COMMANDERS:
		commanders.append(CommanderPlacement.create(c[1], load("res://data/commanders/%s.tres" % c[0])))
	var sites: Array[ObjectiveSite] = []
	for site: Array in SITES:
		sites.append(ObjectiveSite.create(site[0], site[2], site[1]))
	var primaries: Array[PrimaryAssignment] = []
	for p: Array in PRIMARIES:
		primaries.append(PrimaryAssignment.create(p[0], load("res://data/objectives/%s.tres" % p[1])))
	var pool: Array[ObjectiveDef] = []
	for id: StringName in SECONDARY_POOL:
		pool.append(load("res://data/objectives/%s.tres" % id))
	var objectives := ObjectiveSetup.create(sites, primaries, pool, HAND_SIZE, VP_CAP, ROUND_LIMIT)
	var scenario := BattleScenarioDef.create(map, placements, [PackedInt32Array([1, 2])], commanders, objectives)
	var check := BattleFactory.from_scenario(scenario, RulesData.load_default(), 1)
	if not check.is_ok():
		return check.errors
	err = _save(scenario, SCENARIO_PATH)
	if err != OK:
		return PackedStringArray(["saving scenario failed: %s" % error_string(err)])
	return PackedStringArray()


func _save(resource: Resource, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return ResourceSaver.save(resource, path)
