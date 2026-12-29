class_name ActorTypeRegistry
extends RefCounted
## Compiles each ActorDef once and shares the result (20 stacks of Assassins share one UnitType).
## One registry per kind of actor: `compile` is that kind's compiler, called as
## `compile.call(def: ActorDef, stats: StatRegistry, tags: TagRegistry) -> SimResult`.

var _stats: StatRegistry
var _tags: TagRegistry
var _compile: Callable
var _cache: Dictionary[ActorDef, ActorType] = {}


func _init(stats: StatRegistry, tags: TagRegistry, compile: Callable) -> void:
	_stats = stats
	_tags = tags
	_compile = compile


## SimResult with the compiled ActorType (failures are not cached).
func get_type(def: ActorDef) -> SimResult:
	if def != null and _cache.has(def):
		return SimResult.ok(_cache[def])
	var result: SimResult = _compile.call(def, _stats, _tags)
	if result.is_ok():
		_cache[def] = result.value
	return result
