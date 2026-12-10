class_name UnitType
extends RefCounted
## A compiled, immutable unit type: inheritance resolved, defaults filled, validated.
## Shared by every stack of this type. Built by UnitTypeCompiler.

var id: StringName
var display_name: String
var definition: UnitDef
## Base value of every stat, indexed by StatRegistry index.
var base_stats := PackedInt32Array()
## Sorted, deterministic.
var tags: Array[StringName] = []
var movement_mode: StringName
## Footprint size (the non-modifiable `size` stat), cached for the movement hot path.
var size: int


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)
