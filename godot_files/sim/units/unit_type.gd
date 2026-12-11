class_name UnitType
extends RefCounted
## A compiled, immutable unit type: inheritance resolved, defaults filled, validated.
## Shared by every stack of this type. Built by UnitTypeCompiler.

var id: StringName
var display_name: String
var definition: UnitDef
## Base value of every stat, indexed by StatRegistry index.
var base_stats := PackedInt32Array()
## Declared tags after inheritance, sorted.
var tags: Array[StringName] = []
## `tags` expanded through `grants` (docs/design/tags.md §2), sorted. Rules match against this.
var effective_tags: Array[StringName] = []
## Abilities after inheritance, in declaration order (parent first).
var abilities: Array[AbilityDef] = []
var movement_mode: StringName
## Footprint size (the non-modifiable `size` stat), cached for the movement hot path.
var size: int


## Effective tags of the type itself (units add runtime grants on top: BattleUnit.has_tag).
func has_tag(tag: StringName) -> bool:
	return effective_tags.has(tag)
