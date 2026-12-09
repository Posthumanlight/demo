class_name BattleUnit
extends RefCounted
## A unit taking part in a battle. Position changes only through BattleState.move_unit.

var id: int
var def: UnitDef
var side: int
var anchor: Vector2i


func _init(p_id: int, p_def: UnitDef, p_side: int, p_anchor: Vector2i) -> void:
	id = p_id
	def = p_def
	side = p_side
	anchor = p_anchor


func size() -> int:
	return def.footprint_size


func cells() -> Array[Vector2i]:
	return Footprint.cells(anchor, size())


func has_tag(tag: StringName) -> bool:
	return def.has_tag(tag)


func move_budget() -> int:
	return GridMath.tiles_to_budget(def.move)
