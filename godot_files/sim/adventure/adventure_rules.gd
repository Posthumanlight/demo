class_name AdventureRules
extends RefCounted
## All adventure-map content, checked and indexed by id: terrain, resources, map objects, region themes, content
## profiles, heroes with their stats, levels and talents, units with their powers and prices, how guards are made up, the start of a match and the generator's tuning. Created
## once by a composition root and passed in (no autoload); read-only, so worker threads may share it.

const ROOT := "res://data/adventure/"
## Terrain that roads are painted with.
const ROAD := &"road"
## The resource everything is counted in.
const GOLD := &"gold"

var tuning: WorldGenTuning
var match_start: MatchStartDef
var guard_armies: GuardArmyDef
var hero_growth: HeroGrowthDef
## The map stats of heroes (HeroStatIds).
var hero_stats: StatRegistry

var _terrains: Dictionary[StringName, Resource] = {}
var _resources: Dictionary[StringName, Resource] = {}
var _objects: Dictionary[StringName, Resource] = {}
var _themes: Dictionary[StringName, Resource] = {}
var _contents: Dictionary[StringName, Resource] = {}
var _heroes: Dictionary[StringName, Resource] = {}
var _talents: Dictionary[StringName, Resource] = {}
var _units: Dictionary[StringName, UnitType] = {}
var _unit_power := UnitPowerTable.new()
var _unit_prices := UnitPriceTable.new()


## SimResult with the rules, or every problem found in the content.
static func create(content: AdventureContent) -> SimResult:
	var errors := PackedStringArray()
	var rules := new()
	rules.tuning = content.tuning
	rules.match_start = content.match_start
	rules._terrains = _index(content.terrains, "terrains", errors)
	rules._resources = _index(content.resources, "resources", errors)
	rules._objects = _index(content.objects, "objects", errors)
	rules._themes = _index(content.themes, "themes", errors)
	rules._contents = _index(content.contents, "content profiles", errors)
	rules._heroes = _index(content.heroes, "heroes", errors)
	rules._talents = _index(content.talents, "talents", errors)
	rules.hero_growth = content.hero_growth
	var stats := StatRegistry.create(content.hero_stat_catalog, HeroStatIds.REQUIRED)
	rules.hero_stats = stats.value
	for problem in stats.errors:
		errors.append("hero stats: %s" % problem)
	rules.guard_armies = content.guard_armies
	errors.append_array(rules._take_units(content))
	errors.append_array(rules._validate())
	return SimResult.ok(rules) if errors.is_empty() else SimResult.fail(errors)


## The shipped content. Invalid shipped content is a programming error (covered by tests).
static func load_default() -> AdventureRules:
	var result := create(AdventureContent.load_from(ROOT))
	if not result.is_ok():
		push_error("invalid shipped adventure content: %s" % [result.errors])
		return null
	return result.value


## Lookups by id; null for an unknown id.
func terrain(id: StringName) -> AdventureTerrainDef:
	return _terrains.get(id)


func resource(id: StringName) -> GameResourceDef:
	return _resources.get(id)


func object_def(id: StringName) -> MapObjectDef:
	return _objects.get(id)


func theme(id: StringName) -> RegionThemeDef:
	return _themes.get(id)


func content(id: StringName) -> RegionContentDef:
	return _contents.get(id)


func hero(id: StringName) -> HeroDef:
	return _heroes.get(id)


func talent(id: StringName) -> TalentDef:
	return _talents.get(id)


func unit(id: StringName) -> UnitType:
	return _units.get(id)


## What one creature is worth; 0 for an unknown unit.
func unit_power(id: StringName) -> int:
	return _unit_power.power_of(id)


## Gold for one creature as a mercenary, before any discount; 0 for an unknown unit.
func unit_price(id: StringName) -> int:
	return _unit_prices.number_of(id)


## How many creatures of a known unit make up a strength: rounded to the nearest, at least one.
func units_for(id: StringName, strength: int) -> int:
	var power := unit_power(id)
	return clampi((strength + power / 2) / power, 1, ArmyStack.MAX_COUNT)


## Every terrain id, sorted.
func terrain_ids() -> Array[StringName]:
	return _sorted_ids(_terrains)


## Every object id, sorted.
func object_ids() -> Array[StringName]:
	return _sorted_ids(_objects)


## Every resource id, sorted.
func resource_ids() -> Array[StringName]:
	return _sorted_ids(_resources)


## Every resource in the order players see them.
func resources_in_order() -> Array[GameResourceDef]:
	var out: Array[GameResourceDef] = []
	for id in resource_ids():
		out.append(resource(id))
	out.sort_custom(func(a: GameResourceDef, b: GameResourceDef) -> bool:
		return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	return out


## Every hero id, sorted.
func hero_ids() -> Array[StringName]:
	return _sorted_ids(_heroes)


## Every talent id, sorted.
func talent_ids() -> Array[StringName]:
	return _sorted_ids(_talents)


## Every unit type's id, sorted.
func unit_ids() -> Array[StringName]:
	return _sorted_ids(_units)


## The objects of a category, sorted by id.
func objects_in(category: MapObjectDef.Category) -> Array[MapObjectDef]:
	var out: Array[MapObjectDef] = []
	for id in object_ids():
		if object_def(id).category == category:
			out.append(object_def(id))
	return out


## Compiles every unit type now, so that nothing is written later.
func _take_units(content: AdventureContent) -> PackedStringArray:
	var errors := PackedStringArray()
	for def in content.units:
		var compiled := content.battle_rules.unit_types.get_type(def)
		if not compiled.is_ok():
			errors.append_array(compiled.errors)
		elif _units.has(def.id):
			errors.append("two units with id '%s'" % def.id)
		else:
			_units[def.id] = compiled.value
	if content.units.is_empty():
		errors.append("no units")
	for pair: Array in [[_unit_power, content.unit_power_json], [_unit_prices, content.unit_price_json]]:
		var table: UnitNumberTable = pair[0]
		var read := table.read(pair[1])
		errors.append_array(read.errors if not read.is_ok() else table.validate(unit_ids()))
	return errors


func _validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if tuning == null:
		errors.append("no generator tuning")
	else:
		errors.append_array(tuning.validate())
	for id in _sorted_ids(_terrains):
		errors.append_array(terrain(id).validate())
	if not _terrains.has(ROAD):
		errors.append("no terrain '%s'" % ROAD)
	if not _resources.has(GOLD):
		errors.append("no resource '%s'" % GOLD)
	for id in resource_ids():
		errors.append_array(resource(id).validate())
	for id in object_ids():
		errors.append_array(object_def(id).validate(resource_ids()))
	for category: MapObjectDef.Category in MapObjectDef.Category.values():
		if objects_in(category).is_empty():
			errors.append("no object of category %s" % MapObjectDef.Category.keys()[category])
	for id in _sorted_ids(_themes):
		errors.append_array(_validate_theme(theme(id)))
	for id in _sorted_ids(_contents):
		errors.append_array(_validate_content(content(id)))
	for id in hero_ids():
		errors.append_array(hero(id).validate())
	errors.append_array(_validate_talents())
	if guard_armies == null:
		errors.append("no guard armies")
	else:
		errors.append_array(guard_armies.validate())
	if match_start == null:
		errors.append("no match start")
	else:
		errors.append_array(match_start.validate(hero_ids(), resource_ids()))
	return errors


func _validate_talents() -> PackedStringArray:
	var errors := PackedStringArray()
	if hero_growth == null:
		errors.append("no hero growth")
	else:
		errors.append_array(hero_growth.validate())
	if hero_stats == null:
		return errors
	for id in talent_ids():
		errors.append_array(talent(id).validate(hero_stats, talent_ids()))
	# What a hero with every other talent still can't learn needs itself in the end, or something that doesn't exist.
	var learnable: Array[StringName] = []
	var found := true
	while found:
		found = false
		for id in talent_ids():
			if not learnable.has(id) and talent(id).requires.all(learnable.has):
				learnable.append(id)
				found = true
	for id in talent_ids():
		if not learnable.has(id):
			errors.append("talent '%s' can never be learned" % id)
	return errors


func _validate_theme(def: RegionThemeDef) -> PackedStringArray:
	var errors := def.validate()
	errors.append_array(_validate_terrain_use(def, [def.base], true))
	errors.append_array(_validate_terrain_use(def, def.patches.keys(), true))
	errors.append_array(_validate_terrain_use(def, def.ridge.keys(), false))
	return errors


func _validate_terrain_use(def: RegionThemeDef, ids: Array, passable: bool) -> PackedStringArray:
	var errors := PackedStringArray()
	for id: StringName in ids:
		if terrain(id) == null:
			errors.append("theme '%s': unknown terrain '%s'" % [def.id, id])
		elif terrain(id).passable != passable:
			errors.append("theme '%s': '%s' must be %s terrain"
					% [def.id, id, "a passable" if passable else "an impassable"])
	return errors


func _validate_content(def: RegionContentDef) -> PackedStringArray:
	var errors := PackedStringArray()
	for is_city: bool in [false, true]:
		var part := def.for_territory(is_city)
		if part == null:
			errors.append("content '%s': no %s profile" % [def.id, "city" if is_city else "node"])
			continue
		for problem in part.validate():
			errors.append("content '%s': %s" % [def.id, problem])
		for id in part.required:
			if object_def(id) == null:
				errors.append("content '%s': unknown object '%s'" % [def.id, id])
			elif object_def(id).is_node():
				errors.append("content '%s': the node '%s' can't be required" % [def.id, id])
	return errors


## Id -> def; a repeated id is an error.
static func _index(defs: Array, what: String, errors: PackedStringArray) -> Dictionary[StringName, Resource]:
	var out: Dictionary[StringName, Resource] = {}
	for def: Resource in defs:
		var id := StringName(def.get("id"))
		if out.has(id):
			errors.append("two %s with id '%s'" % [what, id])
		out[id] = def
	return out


static func _sorted_ids(index: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(index.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids
