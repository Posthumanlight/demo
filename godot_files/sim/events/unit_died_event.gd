class_name UnitDiedEvent
extends BattleEvent
## A stack lost its last creature and left the grid (attacks-and-damage.md §6, `unit_died`).
## It is now a corpse in the battle state.

const TYPE := &"unit_died"
## killer_id when nothing killed it (or the killer is unknown).
const NO_KILLER := 0

var unit_id: int
var killer_id: int


func _init(p_unit_id: int, p_killer_id: int) -> void:
	unit_id = p_unit_id
	killer_id = p_killer_id


static func from_dict(d: Dictionary) -> UnitDiedEvent:
	return UnitDiedEvent.new(int(d["unit"]), int(d["killer"]))


func event_type() -> StringName:
	return TYPE


## source = the killer (if any), target = the dead unit (now a corpse).
func source_unit_id() -> int:
	return killer_id


func target_unit_id() -> int:
	return unit_id


func _payload() -> Dictionary:
	return {"unit": unit_id, "killer": killer_id}
