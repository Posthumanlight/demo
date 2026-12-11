class_name TagDef
extends Resource
## One tag (docs/design/tags.md §1). Defined in data/tags/tag_catalog.tres.

## Stable snake_case id, e.g. infantry.
@export var id: StringName
## Shown as [Display Name].
@export var display_name: String
## UI grouping only (type, race, faction, keyword, ability, effect, terrain); no rule meaning.
@export var category: StringName
## Tags this tag implies (expanded transitively; §2).
@export var grants: Array[StringName] = []
## Hidden helper tags are not shown to players.
@export var visible := true
@export_multiline var description: String


static func create(p_id: StringName, p_grants: Array[StringName] = [], p_category: StringName = &"",
		p_visible: bool = true) -> TagDef:
	var d := TagDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.category = p_category
	d.grants = p_grants.duplicate()
	d.visible = p_visible
	return d
