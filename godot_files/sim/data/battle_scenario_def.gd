class_name BattleScenarioDef
extends Resource
## A map plus starting units and alliances (docs/design/combat-map.md §5, §13).
## Turned into a live BattleState by BattleFactory.

@export var map: BattleMapDef
@export var placements: Array[UnitPlacement] = []
## At most one commander per side; they have no position.
@export var commanders: Array[CommanderPlacement] = []
## Each entry is a group of allied side ids. Sides not listed are allied with nobody.
@export var alliances: Array[PackedInt32Array] = []
## Sites, primaries and secondaries (docs/design/objectives-and-victory.md). Null = no objective play.
@export var objectives: ObjectiveSetup
## Where each side may place units. Empty = no zone rule (docs/design/combat-map.md §13).
@export var deploy_zones: Array[DeployZone] = []


static func create(p_map: BattleMapDef, p_placements: Array[UnitPlacement],
		p_alliances: Array[PackedInt32Array] = [],
		p_commanders: Array[CommanderPlacement] = [], p_objectives: ObjectiveSetup = null,
			p_deploy_zones: Array[DeployZone] = []) -> BattleScenarioDef:
	var s := BattleScenarioDef.new()
	s.deploy_zones = p_deploy_zones.duplicate()
	s.map = p_map
	s.placements = p_placements.duplicate()
	s.alliances = p_alliances.duplicate()
	s.commanders = p_commanders.duplicate()
	s.objectives = p_objectives
	return s
