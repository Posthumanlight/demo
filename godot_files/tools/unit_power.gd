extends SceneTree
## Brings the numbers per unit that are balanced by hand up to date: data/units/unit_power.json, then data/units/unit_prices.json,
## whose starting values follow from the powers. New units get a starting value, everything else stays as it is. Writes nothing if a
## file can't be read or lists a unit that doesn't exist: its id may just be mistyped.
## Run from the repo root:
##   godot --headless --path godot_files -s res://tools/unit_power.gd
## Arguments (after `--`):
##   --table=power|prices   only this file
##   --all        calculates every value anew. Overwrites what was balanced by hand!
##   --drop       takes out units that don't exist any more
##   --dry-run    only prints what would change

const ToolArgs := preload("res://tools/tool_args.gd")
const TABLES: Array[String] = ["power", "prices"]


func _init() -> void:
	var errors := _run(ToolArgs.parse())
	for error in errors:
		printerr("unit_power: ", error)
	quit(0 if errors.is_empty() else 1)


func _run(args: Dictionary) -> PackedStringArray:
	var chosen := String(args.get("table", ",".join(TABLES))).split(",")
	for table in chosen:
		if not TABLES.has(table):
			return PackedStringArray(["no table '%s' (have: %s)" % [table, ", ".join(TABLES)]])
	var rules := RulesData.load_default()
	var units: Array[UnitType] = []
	for path in ContentIndex.files(ContentIndex.UNITS_ROOT):
		var compiled := rules.unit_types.get_type(load(path))
		if not compiled.is_ok():
			return compiled.errors
		units.append(compiled.value)
	var power := UnitPowerTable.new()
	var powers := _updated(power, UnitPowerTable.PATH, UnitPowerFormula.starting(units, rules.stats), args, chosen.has("power"))
	if not powers.is_ok():
		return powers.errors
	var price := UnitPriceTable.new()
	var prices := _updated(price, UnitPriceTable.PATH, UnitPriceFormula.starting(powers.value), args, chosen.has("prices"))
	if not prices.is_ok():
		return prices.errors
	# Only now, when nothing can be wrong any more.
	var errors := PackedStringArray()
	if chosen.has("power"):
		errors.append_array(_store(power, UnitPowerTable.PATH, powers.value, args))
	if chosen.has("prices"):
		errors.append_array(_store(price, UnitPriceTable.PATH, prices.value, args))
	return errors


## Reads the old file into `table`. SimResult with the new numbers. A table that wasn't chosen keeps its numbers.
static func _updated(table: UnitNumberTable, path: String, starting: Dictionary[StringName, int], args: Dictionary,
		chosen: bool) -> SimResult:
	if FileAccess.file_exists(path):
		# A typo must not cost the values around it: a file that can't be read is never overwritten.
		var read := table.read(FileAccess.get_file_as_string(path))
		if not read.is_ok():
			return read
	return UnitTableUpdate.updated(table, starting, chosen and args.has("all"), args.has("drop") or not chosen)


static func _store(old: UnitNumberTable, path: String, numbers: Dictionary[StringName, int], args: Dictionary) -> PackedStringArray:
	print(path)
	for id in numbers:
		var before := old.number_of(id)
		print("  %-24s %5d%s" % [id, numbers[id], "" if before == numbers[id] else "  (was %s)" % (before if before > 0 else "missing")])
	for id in old.ids():
		if not numbers.has(id):
			print("  %-24s dropped (was %d)" % [id, old.number_of(id)])
	if args.has("dry-run"):
		return PackedStringArray()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return PackedStringArray(["can't write %s: %s" % [path, error_string(FileAccess.get_open_error())]])
	file.store_string(old.to_text(numbers))
	return PackedStringArray()
