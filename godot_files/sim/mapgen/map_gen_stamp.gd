class_name MapGenStamp
extends Resource
## An ASCII set-piece written with orbit writes (procedural-battle-maps.md §3, §8).
## Legend: `.` OPEN, `,` ROUGH, `w` LOW obstacle, `W` HIGH obstacle, `~` WATER, space = leave as is.

const LEGEND := ".,wW~ "

@export var id: StringName = &""
@export var rows: PackedStringArray = PackedStringArray()


static func create(p_id: StringName, p_rows: PackedStringArray) -> MapGenStamp:
	var s := MapGenStamp.new()
	s.id = p_id
	s.rows = p_rows
	return s


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if rows.is_empty():
		errors.append("stamp '%s' has no rows" % id)
		return errors
	for y in rows.size():
		var row := rows[y]
		if row.length() != rows[0].length():
			errors.append("stamp '%s' rows must all have the same length (row %d)" % [id, y])
		for x in row.length():
			if not LEGEND.contains(row[x]):
				errors.append("stamp '%s' has unknown character '%s' at row %d, column %d" % [id, row[x], y, x])
	if rows[0].length() == 0:
		errors.append("stamp '%s' rows are empty" % id)
	return errors
