class_name TerrainDef
extends Resource
## A terrain type on the battle grid (docs/design/combat-map.md §3).
## Rules data only: visuals (colour, how tall a wall looks) are mapped by `id` on the client.

## Effect on line of sight (attacks-and-damage.md §3): CLEAR none; BLOCKS a line passing through it is blocked;
## CONCEALS a unit whose whole footprint stands on such cells can't see or be seen.
enum Sight { CLEAR, BLOCKS, CONCEALS }

@export var id: StringName
@export var display_name: String
## Whether ground units may enter or stand on this terrain.
@export var passable: bool = true
## Multiplies the cost of steps entering this terrain. Must be >= 1.
@export_range(1, 10) var move_cost_multiplier: int = 1
## Line of sight effect. BLOCKS needs impassable terrain, CONCEALS passable terrain.
@export var sight: Sight = Sight.CLEAR


static func create(p_id: StringName, p_passable: bool, p_multiplier: int = 1, p_sight: Sight = Sight.CLEAR) -> TerrainDef:
	var t := TerrainDef.new()
	t.id = p_id
	t.display_name = String(p_id).capitalize()
	t.passable = p_passable
	t.move_cost_multiplier = p_multiplier
	t.sight = p_sight
	return t


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("terrain has an empty id")
	if move_cost_multiplier < 1:
		errors.append("terrain '%s': move_cost_multiplier must be >= 1" % id)
	if passable and sight == Sight.BLOCKS:
		errors.append("terrain '%s': blocking terrain must be impassable" % id)
	if not passable and sight == Sight.CONCEALS:
		errors.append("terrain '%s': concealing terrain must be passable" % id)
	return errors
