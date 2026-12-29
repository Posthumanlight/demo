class_name UnitBadge
extends RefCounted
## A unit type as a small picture with a number: its portrait (UnitVisualDef.portrait), or its initials as long as there is none.

const SIZE := 44
const COLOR := Color(0.28, 0.3, 0.36)


## `visuals` may be null. A `count` of 0 shows no number.
static func create(type: UnitType, visuals: UnitVisualCatalog, count: int, side := SIZE) -> Control:
	var visual := visuals.visual_for(type.definition) if visuals != null else null
	var tile := IconTile.create(visual.portrait if visual != null else null, TurnFeedModel.initials_of(type.display_name), COLOR, side)
	if count > 0:
		IconBadge.add(tile, str(count), Control.PRESET_BOTTOM_RIGHT)
	return tile
