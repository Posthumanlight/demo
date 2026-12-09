class_name TerrainDef
extends Resource
## A terrain type on the battle grid (docs/design/combat-map.md §3).
## Rules data only: visuals are mapped by `id` on the client.

@export var id: StringName
@export var display_name: String
## Whether ground units may enter or stand on this terrain.
@export var passable: bool = true
## Multiplies the cost of steps entering this terrain. Must be >= 1.
@export_range(1, 10) var move_cost_multiplier: int = 1
## Obstacle height, used only for line of sight. Must be 0 for passable terrain.
@export_range(0, 10) var height: int = 0


static func create(p_id: StringName, p_passable: bool, p_multiplier: int = 1, p_height: int = 0) -> TerrainDef:
	var t := TerrainDef.new()
	t.id = p_id
	t.display_name = String(p_id).capitalize()
	t.passable = p_passable
	t.move_cost_multiplier = p_multiplier
	t.height = p_height
	return t


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("terrain has an empty id")
	if move_cost_multiplier < 1:
		errors.append("terrain '%s': move_cost_multiplier must be >= 1" % id)
	if height < 0:
		errors.append("terrain '%s': height must be >= 0" % id)
	if passable and height != 0:
		errors.append("terrain '%s': passable terrain must have height 0" % id)
	return errors
