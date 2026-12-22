class_name WorldCheck
extends RefCounted
## One thing a finished map must be, or the attempt is thrown away (strategic-map-generation.md §6). Stateless; reads
## only the map, its metrics and the template it was made from. Register new checks on WorldGenerator.


## What is wrong; empty = passed.
func problems(_map: AdventureMapDef, _metrics: WorldMetrics, _template: WorldTemplate,
		_rules: AdventureRules) -> PackedStringArray:
	push_error("WorldCheck.problems must be overridden")
	return PackedStringArray()
