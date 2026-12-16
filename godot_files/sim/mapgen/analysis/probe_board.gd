class_name ProbeBoard
extends RefCounted
## An empty battle board for measuring a map (docs/design/procedural-battle-maps.md §6): a real BattleState
## (grid, one side, the given rules, a fixed BattleRandom) with no units, plus ground probe units of each
## footprint size. Probes are never added to the state, so nothing occupies the board and every movement rule
## answers exactly as it would for a real ground unit on an empty map.

const PROBE_SIDE := 1

var state: BattleState
var _rules: RulesData
var _probes: Dictionary[int, BattleUnit] = {}


func _init(map: BattleMapDef, rules: RulesData) -> void:
	_rules = rules
	var relations := SideRelations.new(PackedInt32Array([PROBE_SIDE]))
	state = BattleState.new(BattleGrid.new(map), relations, rules, BattleRandom.new(0))


## A ground unit with a `size`×`size` footprint (cached per size), anchored at (0, 0) and not on the board.
## Its id is `size`; no unit is on the board, so the id never matters to the rules.
func probe(size: int) -> BattleUnit:
	if _probes.has(size):
		return _probes[size]
	var def := UnitDef.create(StringName("probe_%d" % size), {StatIds.SIZE: size}, [], UnitDef.MODE_GROUND)
	var compiled := UnitTypeCompiler.compile(def, _rules.stats, _rules.tags)
	if not compiled.is_ok():
		push_error("ProbeBoard: probe of size %d does not compile: %s" % [size, compiled.errors])
		return null
	var unit := BattleUnit.create(size, compiled.value, PROBE_SIDE, Vector2i.ZERO, 1, _rules.stats, _rules.tags)
	_probes[size] = unit
	return unit
