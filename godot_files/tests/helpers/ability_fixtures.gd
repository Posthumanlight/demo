class_name AbilityFixtures
extends RefCounted
## Active abilities built in code for ability tests (docs/design/abilities.md §3–6). Small builders for the
## data blocks; later tasks extend this. The shipped .tres abilities are tested separately.


## A generic active ability: `targeting`, `operations`, optional `costs`.
static func active(id: StringName, targeting: AbilityTargeting, operations: Array[AbilityOperation],
		costs: Array[AbilityCost] = [], consumes_action: bool = true, ends_turn: bool = false) -> AbilityDef:
	var d := AbilityDef.new()
	d.id = id
	d.display_name = String(id).capitalize()
	d.kind = AbilityDef.Kind.ACTIVE
	d.targeting = targeting
	d.operations = operations.duplicate()
	d.costs = costs.duplicate()
	d.consumes_action = consumes_action
	d.ends_turn = ends_turn
	return d


## Commander Strike: a free skill on a hostile unit (no range or LOS), TP `tp` from the side,
## damage `flat + magic × magic_percent %`.
static func strike(flat: int = 15, magic_percent: int = 300, tp: int = 5) -> AbilityDef:
	var targeting := unit_targeting(TargetFilter.Relation.HOSTILE)
	var ops: Array[AbilityOperation] = [deal_damage(formula(flat, [term(CommanderStatIds.MAGIC, magic_percent)]))]
	var costs: Array[AbilityCost] = [pool_cost(CommanderStatIds.TACTICS_POINTS, tp, PoolCost.Scope.SIDE)]
	return active(&"strike", targeting, ops, costs, false)


## Commander Bombard: a 2×2 square (top-left = the aimed cell) hitting hostiles only, TP `tp` from the side,
## damage `flat + magic × magic_percent %` to each.
static func bombard(flat: int = 10, magic_percent: int = 200, tp: int = 8) -> AbilityDef:
	var targeting := cell_targeting(square(2), TargetFilter.Relation.HOSTILE)
	var ops: Array[AbilityOperation] = [deal_damage(formula(flat, [term(CommanderStatIds.MAGIC, magic_percent)]))]
	var costs: Array[AbilityCost] = [pool_cost(CommanderStatIds.TACTICS_POINTS, tp, PoolCost.Scope.SIDE)]
	return active(&"bombard", targeting, ops, costs)


static func filter(relation: TargetFilter.Relation, query: TagQuery = null) -> TargetFilter:
	var f := TargetFilter.new()
	f.relation = relation
	f.query = query
	return f


static func unit_targeting(relation: TargetFilter.Relation, max_range: int = -1, line_of_sight: bool = false,
		allow_corpses: bool = false) -> UnitTargeting:
	var t := UnitTargeting.new()
	t.filter = filter(relation)
	t.range = max_range
	t.requires_line_of_sight = line_of_sight
	t.allow_corpses = allow_corpses
	return t


static func cell_targeting(shape: AreaShape, relation: TargetFilter.Relation = TargetFilter.Relation.HOSTILE,
		max_range: int = -1) -> CellTargeting:
	var t := CellTargeting.new()
	t.shape = shape
	t.area_filter = filter(relation)
	t.range = max_range
	return t


static func square(size: int) -> SquareShape:
	var s := SquareShape.new()
	s.size = size
	return s


static func line(length: int, width: int = 1) -> LineShape:
	var s := LineShape.new()
	s.length = length
	s.width = width
	return s


static func pool_cost(pool: StringName, amount: int, scope: PoolCost.Scope = PoolCost.Scope.OWN) -> PoolCost:
	var c := PoolCost.new()
	c.pool = pool
	c.amount = amount
	c.scope = scope
	return c


static func cooldown(turns: int) -> CooldownCost:
	var c := CooldownCost.new()
	c.turns = turns
	return c


static func term(stat: StringName, percent: int, role: StringName = ConditionContext.SELF) -> AmountTerm:
	var t := AmountTerm.new()
	t.role = role
	t.stat = stat
	t.percent = percent
	return t


static func formula(flat: int, terms: Array[AmountTerm] = []) -> AmountFormula:
	var f := AmountFormula.new()
	f.flat = flat
	f.terms = terms.duplicate()
	return f


static func deal_damage(amount_formula: AmountFormula, ignores_defence: bool = false) -> DealDamageOperation:
	var amount := FormulaDamage.new()
	amount.formula = amount_formula
	var op := DealDamageOperation.new()
	op.amount = amount
	op.ignores_defence = ignores_defence
	return op


static func attack_damage(percent: int) -> DealDamageOperation:
	var amount := AttackDamage.new()
	amount.percent = percent
	var op := DealDamageOperation.new()
	op.amount = amount
	return op


static func grant_extra_turn() -> GrantExtraTurnOperation:
	return GrantExtraTurnOperation.new()


static func resurrect_op(amount_formula: AmountFormula) -> ResurrectOperation:
	var op := ResurrectOperation.new()
	op.amount = amount_formula
	return op


## Commander Resurrect: an own-side unit or corpse gets `flat + magic × magic_percent %` HP that revives
## creatures, TP `tp` from the side, one action, ends the turn.
static func resurrect(flat: int = 20, magic_percent: int = 1000, tp: int = 10) -> AbilityDef:
	var targeting := unit_targeting(TargetFilter.Relation.OWN_SIDE, -1, false, true)
	var ops: Array[AbilityOperation] = [resurrect_op(formula(flat, [term(CommanderStatIds.MAGIC, magic_percent)]))]
	var costs: Array[AbilityCost] = [pool_cost(CommanderStatIds.TACTICS_POINTS, tp, PoolCost.Scope.SIDE)]
	return active(&"resurrect", targeting, ops, costs, true, true)


## Commander Rally: a friendly unit takes a full extra turn after the current turn, TP `tp` from the side, one action.
static func rally(tp: int = 8) -> AbilityDef:
	var targeting := unit_targeting(TargetFilter.Relation.FRIENDLY)
	var ops: Array[AbilityOperation] = [grant_extra_turn()]
	var costs: Array[AbilityCost] = [pool_cost(CommanderStatIds.TACTICS_POINTS, tp, PoolCost.Scope.SIDE)]
	return active(&"rally", targeting, ops, costs)
