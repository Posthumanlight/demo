class_name BattleBuilder
extends RefCounted
## Fluent builder for battle states in tests (test-only; exclude tests/ from exports). Usage:
##   var state := BattleBuilder.new().map(["A..", ".W."]).unit(1, Vector2i(0, 0)).build()
##   ...unit(2, Vector2i(2, 0)).with_stats({StatIds.ATTACK: 6}).count(10)...
## Units get ids 1, 2, 3... in the order they are added. Uses the shipped stat catalog.
## Map legend (same as docs/design): . open, , rough (x2), ~ water, w low wall (see-through), W high wall (blocks
## sight), ^ forest (conceals).
## Any other character in map rows is treated as open ground (handy for marking units in diagrams).

var open := TerrainDef.create(&"open", true, 1)
var rough := TerrainDef.create(&"rough", true, 2)
var water := TerrainDef.create(&"water", false, 1)
var low_wall := TerrainDef.create(&"low_wall", false, 1)
var high_wall := TerrainDef.create(&"high_wall", false, 1, TerrainDef.Sight.BLOCKS)
var forest := TerrainDef.create(&"forest", true, 1, TerrainDef.Sight.CONCEALS)

var _rows := PackedStringArray()
var _placements: Array[UnitPlacement] = []
var _commanders: Array[CommanderPlacement] = []
var _alliances: Array[PackedInt32Array] = []
var _objectives: ObjectiveSetup
var _zones: Array[DeployZone] = []
var _rules: RulesData
var _seed := 1


func legend() -> Dictionary[String, TerrainDef]:
	return {".": open, ",": rough, "~": water, "w": low_wall, "W": high_wall, "^": forest}


func rules() -> RulesData:
	if _rules == null:
		_rules = RulesData.load_default()
	return _rules


## Seeds the battle's random generator (default 1).
func with_seed(p_seed: int) -> BattleBuilder:
	_seed = p_seed
	return self


## Builds against these rules instead of the shipped ones.
func with_rules(p_rules: RulesData) -> BattleBuilder:
	_rules = p_rules
	return self


func map(rows: Array) -> BattleBuilder:
	_rows = PackedStringArray()
	for row: String in rows:
		_rows.append(_normalize_row(row))
	return self


func unit(side: int, anchor: Vector2i, size: int = 1, move: int = 5,
		mode: StringName = UnitDef.MODE_GROUND, tags: Array[StringName] = []) -> BattleBuilder:
	var stats := {StatIds.SIZE: size, StatIds.MOVEMENT: move}
	var def := UnitDef.create(StringName("u%d" % (_placements.size() + 1)), stats, tags, mode)
	_placements.append(UnitPlacement.create(def, side, anchor))
	return self


## Places a stack of the given unit def (e.g. a variant with a `parent`). Stacks placed with the same def share
## its type (and with_stats on one changes the def for all of them).
func typed_unit(def: UnitDef, side: int, anchor: Vector2i) -> BattleBuilder:
	_placements.append(UnitPlacement.create(def, side, anchor))
	return self


func flyer(side: int, anchor: Vector2i, size: int = 1, move: int = 5) -> BattleBuilder:
	return unit(side, anchor, size, move, UnitDef.MODE_FLYING)


## Sets base stats (stat id -> value) of the most recently added unit.
func with_stats(values: Dictionary) -> BattleBuilder:
	var def := _placements.back().unit as UnitDef
	for id: StringName in values:
		def.stats[id] = values[id]
	return self


## Gives the most recently added unit an ability (e.g. a passive from data/abilities/).
func with_ability(ability: AbilityDef) -> BattleBuilder:
	(_placements.back().unit as UnitDef).abilities.append(ability)
	return self


## Sets the creature count of the most recently added unit.
func count(n: int) -> BattleBuilder:
	_placements.back().count = n
	return self


## Adds a side's commander (inline def "c<side>"); its stats are given here, not by with_stats.
func commander(side: int, stats: Dictionary = {}, abilities: Array[AbilityDef] = [],
		tags: Array[StringName] = []) -> BattleBuilder:
	var def := CommanderDef.create(StringName("c%d" % side), stats, tags)
	def.abilities.append_array(abilities)
	_commanders.append(CommanderPlacement.create(side, def))
	return self


func alliance(sides: Array) -> BattleBuilder:
	_alliances.append(PackedInt32Array(sides))
	return self


## Adds an objective site (creates the objective setup on first use).
func site(id: StringName, cell: Vector2i, display_name: String = "") -> BattleBuilder:
	_setup().sites.append(ObjectiveSite.create(id, cell, display_name))
	return self


func primary(side: int, def: ObjectiveDef) -> BattleBuilder:
	_setup().primaries.append(PrimaryAssignment.create(side, def))
	return self


func secondaries(pool: Array, hand_size: int = 2) -> BattleBuilder:
	var setup := _setup()
	setup.secondary_pool.clear()
	for def: ObjectiveDef in pool:
		setup.secondary_pool.append(def)
	setup.hand_size = hand_size
	return self


func vp_cap(n: int) -> BattleBuilder:
	_setup().vp_cap = n
	return self


func round_limit(n: int) -> BattleBuilder:
	_setup().round_limit = n
	return self


## Adds a deploy zone for the given sides (any zone makes the factory enforce the zone rule).
func deploy_zone(sides: Array, cells: Array) -> BattleBuilder:
	var typed: Array[Vector2i] = []
	for cell: Vector2i in cells:
		typed.append(cell)
	_zones.append(DeployZone.create(PackedInt32Array(sides), typed))
	return self


func _setup() -> ObjectiveSetup:
	if _objectives == null:
		_objectives = ObjectiveSetup.new()
	return _objectives


func scenario() -> BattleScenarioDef:
	var parsed := AsciiMapParser.parse(_rows, legend())
	assert(parsed.is_ok(), "BattleBuilder: bad map: %s" % [parsed.errors])
	return BattleScenarioDef.create(parsed.value, _placements, _alliances, _commanders, _objectives, _zones)


## Builds the state; returns null (and the calling test should fail) if the setup is invalid.
func build() -> BattleState:
	var result := BattleFactory.from_scenario(scenario(), rules(), _seed)
	if not result.is_ok():
		printerr("BattleBuilder: invalid scenario: %s" % [result.errors])
		return null
	return result.value


func _normalize_row(row: String) -> String:
	var known := legend()
	var out := ""
	for ch in row:
		out += ch if known.has(ch) else "."
	return out
