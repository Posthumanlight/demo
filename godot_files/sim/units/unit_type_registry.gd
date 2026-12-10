class_name UnitTypeRegistry
extends RefCounted
## Compiles each UnitDef once and shares the result (20 stacks of Troopers share one UnitType).

var _stats: StatRegistry
var _cache: Dictionary[UnitDef, UnitType] = {}


func _init(stat_registry: StatRegistry) -> void:
	_stats = stat_registry


## SimResult with the compiled UnitType (failures are not cached).
func get_type(def: UnitDef) -> SimResult:
	if def != null and _cache.has(def):
		return SimResult.ok(_cache[def])
	var result := UnitTypeCompiler.compile(def, _stats)
	if result.is_ok():
		_cache[def] = result.value
	return result
