class_name PoolDef
extends Resource
## A resource pool: a current value capped by a stat (docs/design/units-and-stats.md §5).

@export var id: StringName
## Stat that caps the pool (e.g. max_energy).
@export var max_stat: StringName
## Optional stat added at the start of the owner's turn (e.g. energy_regen).
@export var regen_stat: StringName = &""
@export var start_full: bool = true


static func create(p_id: StringName, p_max_stat: StringName, p_regen_stat: StringName = &"",
		p_start_full: bool = true) -> PoolDef:
	var p := PoolDef.new()
	p.id = p_id
	p.max_stat = p_max_stat
	p.regen_stat = p_regen_stat
	p.start_full = p_start_full
	return p
