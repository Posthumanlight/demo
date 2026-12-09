class_name UnitDef
extends Resource
## A unit type: the rules-relevant stats (docs/design/combat-map.md §4, §6, §7, §9).
## Visuals (models, colours) are mapped by `id` on the client.

const MODE_GROUND := &"ground"
const MODE_FLYING := &"flying"

@export var id: StringName
@export var display_name: String
## Footprint is footprint_size x footprint_size cells.
@export_range(1, 3) var footprint_size: int = 1
## Movement allowance in tiles; the budget in cost units is GridMath.tiles_to_budget(move).
@export_range(0, 20) var move: int = 5
## Selects the movement rule set (see MovementRulesFactory).
@export var movement_mode: StringName = MODE_GROUND
## Free-form snake_case labels that rules may check (e.g. &"ignores_zoc").
@export var tags: Array[StringName] = []


static func create(p_id: StringName, p_size: int = 1, p_move: int = 5,
		p_mode: StringName = MODE_GROUND, p_tags: Array[StringName] = []) -> UnitDef:
	var d := UnitDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.footprint_size = p_size
	d.move = p_move
	d.movement_mode = p_mode
	d.tags = p_tags.duplicate()
	return d


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("unit has an empty id")
	if footprint_size < 1 or footprint_size > 3:
		errors.append("unit '%s': footprint_size must be 1..3" % id)
	if move < 0:
		errors.append("unit '%s': move must be >= 0" % id)
	return errors
