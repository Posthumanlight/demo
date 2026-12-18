class_name SandboxArmyEditor
extends RefCounted
## Demo only (docs/design/deployment.md "Sandbox demo"): adds or removes units during turn 0 by editing the
## scenario, which the sandbox then rebuilds the battle from. The sim never adds or removes units itself, so unit
## and commander ids and "initial state + seed + order log" stay valid. Statics only; inputs are never mutated.
## Placement i is unit i + 1 (BattleFactory numbers units in placement order).

## Creatures in an added stack.
const DEFAULT_COUNT := 5


## `scenario` with every placement re-anchored to its living unit's anchor in `state` (turn-0 moves are kept).
static func current_scenario(scenario: BattleScenarioDef, state: BattleState) -> BattleScenarioDef:
	var placements: Array[UnitPlacement] = []
	for i in scenario.placements.size():
		var source := scenario.placements[i]
		var unit := state.unit(i + 1)
		var anchor := unit.anchor if unit != null else source.anchor
		placements.append(UnitPlacement.create(source.unit, source.side, anchor, source.count))
	return BattleScenarioDef.create(scenario.map, placements, scenario.alliances, scenario.commanders,
		scenario.objectives, scenario.deploy_zones)


## Value: the current scenario plus a stack of `def` for `side` (DEFAULT_COUNT creatures) on a random legal anchor
## of the side's zone (DeploymentRules.legal_anchors; `rng` picks). Fails when the zone has no room.
static func add_unit(scenario: BattleScenarioDef, state: BattleState, def: UnitDef, side: int, rules: RulesData,
		rng: RandomNumberGenerator) -> SimResult:
	var type_result := rules.unit_types.get_type(def)
	if not type_result.is_ok():
		return type_result
	var type: UnitType = type_result.value
	var anchors := DeploymentRules.legal_anchors(state, side, type.size)
	if anchors.is_empty():
		return SimResult.fail(PackedStringArray(["No room for %s in side %d's deploy zone." % [type.display_name, side]]))
	var edited := current_scenario(scenario, state)
	edited.placements.append(UnitPlacement.create(def, side, anchors[rng.randi_range(0, anchors.size() - 1)],
		DEFAULT_COUNT))
	return SimResult.ok(edited)


## Value: the current scenario without unit `unit_id`. Refused for a side's last unit (the battle would end at once).
static func remove_unit(scenario: BattleScenarioDef, state: BattleState, unit_id: int) -> SimResult:
	var unit := state.unit(unit_id)
	if unit == null or unit_id > scenario.placements.size():
		return SimResult.fail(PackedStringArray(["No unit %d to remove." % unit_id]))
	var same_side := 0
	for other in state.sorted_units():
		if other.side == unit.side:
			same_side += 1
	if same_side <= 1:
		return SimResult.fail(PackedStringArray(["A side needs at least one unit."]))
	var edited := current_scenario(scenario, state)
	edited.placements.remove_at(unit_id - 1)
	return SimResult.ok(edited)
