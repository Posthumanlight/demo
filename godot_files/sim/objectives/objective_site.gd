class_name ObjectiveSite
extends Resource
## A one-tile objective site on a battle map (docs/design/objectives-and-victory.md §3).
## Sites belong to the scenario, not the map.

@export var id: StringName
@export var display_name: String = ""
@export var cell := Vector2i.ZERO


static func create(p_id: StringName, p_cell: Vector2i, p_display_name: String = "") -> ObjectiveSite:
	var s := ObjectiveSite.new()
	s.id = p_id
	s.cell = p_cell
	s.display_name = p_display_name
	return s
