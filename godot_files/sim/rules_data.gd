class_name RulesData
extends RefCounted
## The loaded rules content every sim component depends on: the stat registry and compiled unit
## types. Passed in explicitly (no autoload); composition roots create it once.

const DEFAULT_CATALOG := "res://data/stats/stat_catalog.tres"

var stats: StatRegistry
var unit_types: UnitTypeRegistry


static func from_catalog(catalog: StatCatalog) -> SimResult:
	var registry := StatRegistry.create(catalog)
	if not registry.is_ok():
		return registry
	var rules := RulesData.new()
	rules.stats = registry.value
	rules.unit_types = UnitTypeRegistry.new(rules.stats)
	return SimResult.ok(rules)


## The shipped rules. An invalid shipped catalog is a programming error (covered by tests).
static func load_default() -> RulesData:
	var result := from_catalog(load(DEFAULT_CATALOG))
	if not result.is_ok():
		push_error("invalid stat catalog %s: %s" % [DEFAULT_CATALOG, result.errors])
		return null
	return result.value
