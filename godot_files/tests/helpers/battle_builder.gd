class_name BattleBuilder
extends RefCounted
## Fluent builder for battle states in tests (test-only; exclude tests/ from exports). Usage:
##   var state := BattleBuilder.new().map(["A..", ".W."]).unit(1, Vector2i(0, 0)).build()
## Units get ids 1, 2, 3... in the order they are added.
## Map legend (same as docs/design): . open, , rough (x2), ~ water, w low wall, W high wall.
## Any other character in map rows is treated as open ground (handy for marking units in diagrams).

var open := TerrainDef.create(&"open", true, 1, 0)
var rough := TerrainDef.create(&"rough", true, 2, 0)
var water := TerrainDef.create(&"water", false, 1, 0)
var low_wall := TerrainDef.create(&"low_wall", false, 1, 1)
var high_wall := TerrainDef.create(&"high_wall", false, 1, 2)

var _rows := PackedStringArray()
var _placements: Array[UnitPlacement] = []
var _alliances: Array[PackedInt32Array] = []


func legend() -> Dictionary[String, TerrainDef]:
	return {".": open, ",": rough, "~": water, "w": low_wall, "W": high_wall}


func map(rows: Array) -> BattleBuilder:
	_rows = PackedStringArray()
	for row: String in rows:
		_rows.append(_normalize_row(row))
	return self


func unit(side: int, anchor: Vector2i, size: int = 1, move: int = 5,
		mode: StringName = UnitDef.MODE_GROUND, tags: Array[StringName] = []) -> BattleBuilder:
	var def := UnitDef.create(StringName("u%d" % (_placements.size() + 1)), size, move, mode, tags)
	_placements.append(UnitPlacement.create(def, side, anchor))
	return self


func flyer(side: int, anchor: Vector2i, size: int = 1, move: int = 5) -> BattleBuilder:
	return unit(side, anchor, size, move, UnitDef.MODE_FLYING)


func alliance(sides: Array) -> BattleBuilder:
	_alliances.append(PackedInt32Array(sides))
	return self


func scenario() -> BattleScenarioDef:
	var parsed := AsciiMapParser.parse(_rows, legend())
	assert(parsed.is_ok(), "BattleBuilder: bad map: %s" % [parsed.errors])
	return BattleScenarioDef.create(parsed.value, _placements, _alliances)


## Builds the state; returns null (and the calling test should fail) if the setup is invalid.
func build() -> BattleState:
	var result := BattleFactory.from_scenario(scenario())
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
