class_name ActorDef
extends Resource
## What every battle actor definition shares (units and commanders; docs/design/units-and-stats.md §4,
## commanders-in-battle.md): id, name, stats, tags and abilities, with single inheritance through `parent`.
## Compiled once into an ActorType by ActorTypeCompiler (which also validates it). A parent must be of the
## same kind (same script) as its variant.

@export var id: StringName
## Empty = inherited from the parent (or derived from the id).
@export var display_name: String
## Optional: this type is a variant of `parent` (chains allowed).
@export var parent: ActorDef
## Base values by stat id; only values that differ from the default or the parent.
@export var stats: Dictionary[StringName, int] = {}
## Tags added to the parent's.
@export var tags: Array[StringName] = []
## Parent tags this variant doesn't have.
@export var tags_removed: Array[StringName] = []
## Abilities added to the parent's (docs/design/abilities.md).
@export var abilities: Array[AbilityDef] = []
## Ids of parent abilities this variant doesn't have.
@export var abilities_removed: Array[StringName] = []
