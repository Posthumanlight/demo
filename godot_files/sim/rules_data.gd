class_name RulesData
extends RefCounted
## The loaded rules content every sim component depends on: the stat and tag registries and compiled unit
## types. Passed in explicitly (no autoload); composition roots create it once.

const DEFAULT_CATALOG := "res://data/stats/stat_catalog.tres"
const DEFAULT_TAG_CATALOG := "res://data/tags/tag_catalog.tres"

var stats: StatRegistry
var tags: TagRegistry
var unit_types: UnitTypeRegistry


static func from_catalogs(stat_catalog: StatCatalog, tag_catalog: TagCatalog) -> SimResult:
	var stat_registry := StatRegistry.create(stat_catalog)
	if not stat_registry.is_ok():
		return stat_registry
	var tag_registry := TagRegistry.create(tag_catalog)
	if not tag_registry.is_ok():
		return tag_registry
	var rules := RulesData.new()
	rules.stats = stat_registry.value
	rules.tags = tag_registry.value
	rules.unit_types = UnitTypeRegistry.new(rules.stats, rules.tags)
	return SimResult.ok(rules)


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
