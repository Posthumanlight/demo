class_name UnitPlacement
extends Resource
## A stack placed on a battle map at the start of a scenario.

@export var unit: UnitDef
@export var side: int = 1
## Top-left cell of the unit's footprint.
@export var anchor := Vector2i.ZERO
## Creatures in the stack.
@export_range(1, 100000) var count: int = 1


static func create(p_unit: UnitDef, p_side: int, p_anchor: Vector2i, p_count: int = 1) -> UnitPlacement:
	var p := UnitPlacement.new()
	p.unit = p_unit
	p.side = p_side
	p.anchor = p_anchor
	p.count = p_count
	return p
