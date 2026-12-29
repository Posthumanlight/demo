class_name UnitTableUpdate
extends RefCounted
## Brings a table of hand-balanced unit numbers up to date (tools/unit_power.gd).


## SimResult with id -> number: new units get their number in `starting` (which lists every unit), and what was balanced by hand
## stays, unless `all` numbers are asked for anew. Fails on ids without a unit, which may just be mistyped, unless they may be
## dropped.
static func updated(old: UnitNumberTable, starting: Dictionary[StringName, int], all: bool, drop: bool) -> SimResult:
	var out: Dictionary[StringName, int] = {}
	for id in starting:
		var kept := old.number_of(id)
		out[id] = kept if kept > 0 and not all else starting[id]
	var errors := PackedStringArray()
	for id in old.ids():
		if not out.has(id) and not drop:
			errors.append("no unit '%s' (%s %d): correct the id, or drop the line with --drop" % [id, old.noun, old.number_of(id)])
	return SimResult.ok(out) if errors.is_empty() else SimResult.fail(errors)
