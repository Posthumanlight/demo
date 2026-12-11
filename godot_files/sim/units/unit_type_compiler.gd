class_name UnitTypeCompiler
extends RefCounted
## Compiles a UnitDef into a UnitType (docs/design/units-and-stats.md §4.1–4.2): the shared inheritance and
## validation of ActorTypeCompiler plus the unit's own fields (movement mode, size).


static func compile(def: UnitDef, stats: StatRegistry, tag_registry: TagRegistry) -> SimResult:
	return ActorTypeCompiler.compile(def, stats, tag_registry, UnitType.new(), "unit", _unit_fields.bind(stats))


## The movement mode is the last non-empty one in the chain (root default: ground); `size` is cached from the
## non-modifiable `size` stat.
static func _unit_fields(chain: Array[ActorDef], type: ActorType, stats: StatRegistry) -> PackedStringArray:
	var unit_type := type as UnitType
	var mode := &""
	for d in chain:
		var unit_def := d as UnitDef
		if unit_def.movement_mode != &"":
			mode = unit_def.movement_mode
	unit_type.movement_mode = mode if mode != &"" else UnitDef.MODE_GROUND
	unit_type.size = unit_type.base_stats[stats.index_of(StatIds.SIZE)]
	return PackedStringArray()
