extends SceneTree
## Brings data/units/unit_power.json up to date: new units get a starting value from their stats, units that are gone are
## dropped, everything else stays as it is.
## Run from the repo root:
##   godot --headless --path godot_files -s res://tools/unit_power.gd
## Arguments (after `--`):
##   --all        calculates every value anew. Overwrites what was balanced by hand!
##   --dry-run    only prints what would change

const ToolArgs := preload("res://tools/tool_args.gd")


func _init() -> void:
	var errors := _run(ToolArgs.parse())
	for error in errors:
		printerr("unit_power: ", error)
	quit(0 if errors.is_empty() else 1)


func _run(args: Dictionary) -> PackedStringArray:
	var old := UnitPowerTable.new()
	if FileAccess.file_exists(UnitPowerTable.PATH):
		# A typo must not cost the values around it: a file that can't be read is never overwritten.
		var parsed := UnitPowerTable.parse(FileAccess.get_file_as_string(UnitPowerTable.PATH))
		if not parsed.is_ok():
			return parsed.errors
		old = parsed.value
	var rules := RulesData.load_default()
	var units: Array[UnitType] = []
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		var compiled := rules.unit_types.get_type(load(path))
		if not compiled.is_ok():
			return compiled.errors
		units.append(compiled.value)
	var powers := UnitPowerFormula.filled(old, units, rules.stats, args.has("all"))
	for type in units:
		var before := old.power_of(type.id)
		print("%-24s %5d%s" % [type.id, powers[type.id], "" if before == powers[type.id] else "  (was %s)" % (before if before > 0 else "missing")])
	for id in old.ids():
		if not powers.has(id):
			print("%-24s dropped (was %d)" % [id, old.power_of(id)])
	if args.has("dry-run"):
		return PackedStringArray()
	var file := FileAccess.open(UnitPowerTable.PATH, FileAccess.WRITE)
	if file == null:
		return PackedStringArray(["can't write %s: %s" % [UnitPowerTable.PATH, error_string(FileAccess.get_open_error())]])
	file.store_string(UnitPowerFormula.to_text(powers))
	return PackedStringArray()
