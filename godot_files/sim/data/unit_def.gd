class_name UnitDef
extends Resource
## A unit type as authored in data (docs/design/units-and-stats.md §4): one .tres per type in
## data/units/, named <id>.tres. Lists only what differs from the stat defaults or from `parent`.
## Compiled once into a UnitType by UnitTypeCompiler (which also validates it).

const MODE_GROUND := &"ground"
const MODE_FLYING := &"flying"

@export var id: StringName
## Empty = inherited from the parent (or derived from the id).
@export var display_name: String
## Optional: this type is a variant of `parent` (chains allowed).
@export var parent: UnitDef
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
## Selects the movement rules (MovementRulesFactory). Empty = inherited (root default: ground).
@export var movement_mode: StringName = &""


## `p_mode` empty = inherit from the parent (a root without a mode compiles as ground).
static func create(p_id: StringName, p_stats: Dictionary = {}, p_tags: Array[StringName] = [],
		p_mode: StringName = &"", p_parent: UnitDef = null) -> UnitDef:
	var d := UnitDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.stats.assign(p_stats)
	d.tags = p_tags.duplicate()
	d.movement_mode = p_mode
	d.parent = p_parent
	return d
