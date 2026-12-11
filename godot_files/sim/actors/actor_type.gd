class_name ActorType
extends RefCounted
## A compiled, immutable actor type (unit or commander): inheritance resolved, defaults filled, validated.
## Shared by every actor of this type. Built by ActorTypeCompiler; subclasses add their own fields.

var id: StringName
var display_name: String
var definition: ActorDef
## Base value of every stat, indexed by the index of the StatRegistry it was compiled against.
var base_stats := PackedInt32Array()
## Declared tags after inheritance, sorted.
var tags: Array[StringName] = []
## `tags` expanded through `grants` (docs/design/tags.md §2), sorted. Rules match against this.
var effective_tags: Array[StringName] = []
## Abilities after inheritance, in declaration order (parent first).
var abilities: Array[AbilityDef] = []


## Effective tags of the type itself (actors add runtime grants on top: BattleActor.has_tag).
func has_tag(tag: StringName) -> bool:
	return effective_tags.has(tag)
