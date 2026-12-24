class_name FigureFactory
extends RefCounted
## Builds a unit's figure: its visual's model (UnitVisualCatalog, upgrades inherit the base's), else the
## placeholder block. The one place that decides between figure kinds.

const FLYING_LIFT := 0.6

var _catalog: UnitVisualCatalog


## A null catalog builds blocks only.
func _init(catalog: UnitVisualCatalog = null) -> void:
	_catalog = catalog


func make(unit: BattleUnit, side_color: Color) -> UnitFigure:
	var lift := FLYING_LIFT if unit.movement_mode() == UnitDef.MODE_FLYING else 0.0
	return figure(visual_for(unit), unit.size(), side_color, lift)


## The model of `visual`, or a block without one: for everything that stands on a map, units and heroes alike.
static func figure(visual: UnitVisualDef, size: int, color: Color, lift := 0.0) -> UnitFigure:
	if visual != null and visual.scene != null:
		return ModelFigure.create(visual)
	return BlockFigure.create(size, color, lift)


## The unit's visual, or null (a block).
func visual_for(unit: BattleUnit) -> UnitVisualDef:
	return null if _catalog == null else _catalog.visual_for(unit.type.definition)
