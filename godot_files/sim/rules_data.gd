class_name RulesData
extends RefCounted
## The loaded rules content every sim component depends on: the stat and tag registries and the compiled unit
## and commander types. Passed in explicitly (no autoload); composition roots create it once.

const DEFAULT_CATALOG := "res://data/stats/stat_catalog.tres"
const DEFAULT_COMMANDER_CATALOG := "res://data/stats/commander_stat_catalog.tres"
const DEFAULT_TAG_CATALOG := "res://data/tags/tag_catalog.tres"

var stats: StatRegistry
## Stats and pools of commanders (a separate catalog from the unit stats).
var commander_stats: StatRegistry
var tags: TagRegistry
## Compiled UnitTypes (UnitTypeCompiler, against `stats`).
var unit_types: ActorTypeRegistry
## Compiled CommanderTypes (against `commander_stats`).
var commander_types: ActorTypeRegistry


## A null `commander_catalog` loads the shipped one.
static func from_catalogs(stat_catalog: StatCatalog, tag_catalog: TagCatalog,
		commander_catalog: StatCatalog = null) -> SimResult:
	var stat_registry := StatRegistry.create(stat_catalog)
	if not stat_registry.is_ok():
		return stat_registry
	if commander_catalog == null:
		commander_catalog = load(DEFAULT_COMMANDER_CATALOG)
	var commander_registry := StatRegistry.create(
		commander_catalog, CommanderStatIds.REQUIRED, CommanderStatIds.REQUIRED_POOLS)
	if not commander_registry.is_ok():
		return commander_registry
	var tag_registry := TagRegistry.create(tag_catalog)
	if not tag_registry.is_ok():
		return tag_registry
	var rules := RulesData.new()
	rules.stats = stat_registry.value
	rules.commander_stats = commander_registry.value
	rules.tags = tag_registry.value
	rules.unit_types = ActorTypeRegistry.new(rules.stats, rules.tags, UnitTypeCompiler.compile)
	rules.commander_types = ActorTypeRegistry.new(rules.commander_stats, rules.tags, _compile_commander)
	return SimResult.ok(rules)


static func _compile_commander(def: ActorDef, stats: StatRegistry, tags: TagRegistry) -> SimResult:
	if def != null and not def is CommanderDef:
		return SimResult.fail(PackedStringArray(["'%s' is not a commander definition" % def.id]))
	return ActorTypeCompiler.compile(def, stats, tags, CommanderType.new(), "commander")


## A custom stat catalog with the shipped tags (test fixtures).
static func from_catalog(stat_catalog: StatCatalog) -> SimResult:
	return from_catalogs(stat_catalog, load(DEFAULT_TAG_CATALOG))


## The shipped rules. Invalid shipped catalogs are a programming error (covered by tests).
static func load_default() -> RulesData:
	var result := from_catalogs(load(DEFAULT_CATALOG), load(DEFAULT_TAG_CATALOG))
	if not result.is_ok():
		push_error("invalid shipped catalogs: %s" % [result.errors])
		return null
	return result.value
