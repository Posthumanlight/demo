class_name AsciiMapParser
extends RefCounted
## Builds a BattleMapDef from ASCII rows (one character per cell) and a legend
## mapping characters to terrain types. Used by authoring tools and tests.


## Returns SimResult with a BattleMapDef value. The palette holds only the
## terrain types actually used, in order of first appearance (deterministic).
static func parse(rows: PackedStringArray, legend: Dictionary[String, TerrainDef]) -> SimResult:
	if rows.is_empty() or rows[0].is_empty():
		return SimResult.fail(PackedStringArray(["map has no rows"]))
	var width := rows[0].length()
	var errors := PackedStringArray()
	var palette: Array[TerrainDef] = []
	var cells := PackedByteArray()
	for y in rows.size():
		var row := rows[y]
		if row.length() != width:
			errors.append("row %d has length %d, expected %d" % [y, row.length(), width])
			continue
		for x in width:
			var ch := row[x]
			if not legend.has(ch):
				errors.append("unknown terrain character '%s' at (%d, %d)" % [ch, x, y])
				continue
			var terrain: TerrainDef = legend[ch]
			var index := palette.find(terrain)
			if index == -1:
				palette.append(terrain)
				index = palette.size() - 1
			cells.append(index)
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(BattleMapDef.create(width, rows.size(), palette, cells))
