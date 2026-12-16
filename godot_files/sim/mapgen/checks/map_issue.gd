class_name MapIssue
extends RefCounted
## One failed check and the repair that answers it (procedural-battle-maps.md §7).

const CARVE := &"carve"
const ADD_LANE := &"add_lane"
const WIDEN := &"widen"
const THICKEN := &"thicken"
const RETHRESHOLD := &"rethreshold"
const DEEPEN_ZONE := &"deepen_zone"
const REROLL := &"reroll"

var check: StringName = &""
var repair: StringName = &""
## The unit size the issue is about; 0 when it isn't about one size.
var size := 0
## Where the repair should act (may be empty).
var cells: Array[Vector2i] = []
var message := ""


static func create(p_check: StringName, p_repair: StringName, p_size: int, p_cells: Array[Vector2i],
		p_message: String) -> MapIssue:
	var issue := new()
	issue.check = p_check
	issue.repair = p_repair
	issue.size = p_size
	issue.cells = p_cells
	issue.message = p_message
	return issue
