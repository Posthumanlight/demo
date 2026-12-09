class_name MovementRulesFactory
extends RefCounted
## Chooses the movement rules for a unit (docs/design/combat-map.md §7).
## Extend by registration instead of editing rules:
##   - register_mode(&"hover", builder)  adds a movement mode;
##   - register_rule(builder)            adds a rule to every unit (e.g. the future ZoC rule,
##                                       which can check unit tags like &"ignores_zoc").
## Builders are Callables: mode builders take a BattleUnit and return Array[MovementRule];
## rule builders take a BattleUnit and return a MovementRule or null (null = not applicable).

var _modes: Dictionary[StringName, Callable] = {}
var _global_rules: Array[Callable] = []


func _init() -> void:
	register_mode(UnitDef.MODE_GROUND, func(_u: BattleUnit) -> Array[MovementRule]: return ground_rules())
	register_mode(UnitDef.MODE_FLYING, func(_u: BattleUnit) -> Array[MovementRule]: return flying_rules())


## Rules that decide whether a footprint can pass through a position (ground units).
static func transit_rules() -> MovementRuleSet:
	return MovementRuleSet.new([BoundsRule.new(), TerrainPassableRule.new(), UnitBlockingRule.new()])


static func ground_rules() -> Array[MovementRule]:
	return [
		BoundsRule.new(),
		TerrainPassableRule.new(),
		UnitBlockingRule.new(),
		NoCornerCuttingRule.new(transit_rules()),
		TerrainCostRule.new(),
		FreeLandingRule.new(),
	]


## Flyers ignore terrain, units and corners in flight; only bounds and landing apply.
static func flying_rules() -> Array[MovementRule]:
	return [BoundsRule.new(), FreeLandingRule.new()]


func register_mode(mode: StringName, builder: Callable) -> void:
	_modes[mode] = builder


func register_rule(builder: Callable) -> void:
	_global_rules.append(builder)


func supports(mode: StringName) -> bool:
	return _modes.has(mode)


## The rule set for this unit, or null if its movement mode is not registered.
func for_unit(unit: BattleUnit) -> MovementRuleSet:
	if not supports(unit.def.movement_mode):
		return null
	var rules: Array[MovementRule] = []
	rules.assign(_modes[unit.def.movement_mode].call(unit))
	for builder in _global_rules:
		var rule: MovementRule = builder.call(unit)
		if rule != null:
			rules.append(rule)
	return MovementRuleSet.new(rules)
