class_name AdventureTerrainDef
extends Resource
## A terrain type of the adventure map (adventure-map.md §6). Rules data only; colours and models are client data
## keyed by `id`. Separate from the battle's TerrainDef.

@export var id: StringName
@export var display_name: String
## Whether armies may enter it (false for the barriers: mountain, water, dense forest, ruins).
@export var passable := true
## Multiplies the cost of steps entering this terrain.
@export_range(1, 10) var move_cost := 1
## Battle map generator preset for fights on this terrain (battle-integration.md); empty for impassable terrain.
@export var battle_preset: StringName


## Cost factor of entering a tile of this terrain, 0 (TileSearch.BLOCKED) if it can't be entered.
func enter_cost() -> int:
	return move_cost if passable else 0


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("adventure terrain has an empty id")
	if move_cost < 1:
		errors.append("adventure terrain '%s': move_cost must be >= 1" % id)
	if passable and battle_preset == &"":
		errors.append("adventure terrain '%s': passable terrain needs a battle preset" % id)
	return errors
