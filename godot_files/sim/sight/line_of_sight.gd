class_name LineOfSight
extends RefCounted
## Line of sight on the grid (docs/design/attacks-and-damage.md §3): binary, pure grid math, never physics.
## The one entry point for "can this unit see that one"; attacks (AttackTargeting) and unit-targeted abilities
## (UnitTargeting) use it. In order:
##   1. Exemptions (tags): a viewer with `ignores_line_of_sight` or a target with `always_visible` needs no line,
##      and skips concealment too.
##   2. Concealment: a viewer (at `viewer_anchor`) or target standing fully on concealing terrain sees / is seen
##      by no one.
##   3. A clear line (SightLine over BattleSightBlockers) from any viewer cell to any target cell.


## True if `viewer`, standing at `viewer_anchor` (its real anchor or a hypothetical one), can see `target`.
static func can_see(state: BattleState, viewer: BattleUnit, viewer_anchor: Vector2i, target: BattleUnit) -> bool:
	if viewer.has_tag(SightTags.IGNORES_LINE_OF_SIGHT) or target.has_tag(SightTags.ALWAYS_VISIBLE):
		return true
	if Concealment.is_concealed(state.grid, viewer_anchor, viewer.size()) \
			or Concealment.is_concealed(state.grid, target.anchor, target.size()):
		return false
	var blockers := BattleSightBlockers.for_viewer(state, viewer, viewer_anchor, target)
	for from in Footprint.cells(viewer_anchor, viewer.size()):
		for to in target.cells():
			if SightLine.is_clear(from, to, blockers):
				return true
	return false
