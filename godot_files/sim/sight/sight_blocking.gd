class_name SightBlocking
extends RefCounted
## Whether a unit standing in a line blocks it (docs/design/attacks-and-damage.md §3.2): the tag overrides first
## (BLOCKS_SIGHT wins), then the side rule: only units hostile to the viewer block.


static func unit_blocks(state: BattleState, viewer: BattleUnit, occupant: BattleUnit) -> bool:
	if occupant.has_tag(SightTags.BLOCKS_SIGHT):
		return true
	if occupant.has_tag(SightTags.NEVER_BLOCKS_SIGHT):
		return false
	return state.relations.is_hostile(viewer.side, occupant.side)
