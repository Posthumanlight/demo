class_name BattleSightBlockers
extends TerrainSightBlockers
## What blocks one viewer's line to one target in a battle: blocking terrain, plus units that SightBlocking says
## block this viewer. The viewer's cells (at `viewer_anchor`) and the target's cells never block, and neither do
## the viewer and the target themselves wherever they really stand. Built once per LineOfSight.can_see call.

var state: BattleState
var viewer: BattleUnit
var viewer_anchor: Vector2i
var target: BattleUnit


static func for_viewer(p_state: BattleState, p_viewer: BattleUnit, p_viewer_anchor: Vector2i,
		p_target: BattleUnit) -> BattleSightBlockers:
	var b := new()
	b.grid = p_state.grid
	b.state = p_state
	b.viewer = p_viewer
	b.viewer_anchor = p_viewer_anchor
	b.target = p_target
	return b


func blocks(cell: Vector2i) -> bool:
	if Footprint.contains(viewer_anchor, viewer.size(), cell) or Footprint.contains(target.anchor, target.size(), cell):
		return false
	if super(cell):
		return true
	var occupant_id := state.occupancy.unit_at(cell)
	if occupant_id == OccupancyMap.EMPTY or occupant_id == viewer.id or occupant_id == target.id:
		return false
	return SightBlocking.unit_blocks(state, viewer, state.unit(occupant_id))
