extends SceneTree
## Prints generated adventure maps and their metrics (docs/strategic design/strategic-map-generation.md).
## Run from the repo root:
##   godot --headless --path godot_files -s res://tools/worldgen_preview.gd -- --template=border_duel --seeds=1..2
## Arguments (after `--`):
##   --template=<id>        a file in data/adventure/templates/ (default: every template)
##   --seeds=a..b           inclusive seed range (default 1, or 1..20 with --sweep)
##   --sweep                no maps: per template the failures, the share of fair maps, attempts, times and file sizes,
##                          and how often each reason threw an attempt away
##   --save=<file.mwmap>    writes the map (one template, one seed)
##   --dump=<file.json>     writes the map as readable JSON (one template, one seed)
## Legend of the pictures: docs/strategic design/README.md. A seed takes 1 to 5 seconds; for a long sweep start several
## ranges side by side.


func _init() -> void:
	var args := _parse_args()
	var rules := AdventureRules.load_default()
	var library := WorldTemplateLibrary.load_all(WorldTemplateLibrary.DEFAULT_DIR, rules)
	var sweep: bool = args.has("sweep")
	var seeds := _seed_range(String(args.get("seeds", "1..20" if sweep else "1")))
	var problems := library.errors.duplicate()
	var ids: Array = []
	if library.is_ok():
		ids = library.value.keys() if not args.has("template") else [StringName(args["template"])]
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		for id: StringName in ids:
			if not library.value.has(id):
				problems.append("no template '%s' in %s" % [id, WorldTemplateLibrary.DEFAULT_DIR])
	if seeds.is_empty():
		problems.append("--seeds must be a range a..b with a <= b")
	if (args.has("save") or args.has("dump")) and (sweep or ids.size() * seeds.size() != 1):
		problems.append("--save and --dump need one --template and one seed")
	if not problems.is_empty():
		printerr("worldgen_preview: %s" % "; ".join(problems))
		quit(1)
		return
	var generator := WorldGenerator.new(rules)
	var failures := 0
	for id: StringName in ids:
		if sweep:
			failures += _sweep(generator, library.value[id], seeds)
		else:
			for seed_value in seeds:
				failures += _show(generator, rules, WorldGenRequest.create(library.value[id], seed_value), args)
	quit(0 if failures == 0 else 1)


## Returns the number of failures, like _sweep.
func _show(generator: WorldGenerator, rules: AdventureRules, request: WorldGenRequest, args: Dictionary) -> int:
	print("== %s  seed %d" % [request.template.id, request.seed])
	var result := generator.generate(request)
	if not result.is_ok():
		printerr("\n".join(result.errors))
		return 1
	var world: GeneratedWorld = result.value
	print("size %dx%d  attempt %d" % [world.map.size.x, world.map.size.y, world.map.attempt])
	for rows: PackedStringArray in [AdventureMapAscii.feature_rows(world.map, rules),
			AdventureMapAscii.territory_rows(world.map)]:
		print("\n".join(rows) + "\n")
	print(JSON.stringify(world.metrics.to_dict(), "  "))
	if args.has("save"):
		var saved := AdventureMapFile.write(String(args["save"]), world.map)
		if not saved.is_ok():
			printerr("\n".join(saved.errors))
			return 1
		print("saved %s (%d bytes)" % [args["save"], saved.value])
	if args.has("dump"):
		var file := FileAccess.open(String(args["dump"]), FileAccess.WRITE)
		if file == null:
			printerr("can't write %s: %s" % [args["dump"], error_string(FileAccess.get_open_error())])
			return 1
		file.store_string(JSON.stringify(world.map.to_dict(), "  "))
	return 0


func _sweep(generator: WorldGenerator, template: WorldTemplate, seeds: Array[int]) -> int:
	var failed := PackedStringArray()
	var unfair := PackedStringArray()
	var reasons := {}
	var attempts := 0
	var slowest := 0
	var largest_file := 0
	var started := Time.get_ticks_msec()
	for seed_value in seeds:
		var t0 := Time.get_ticks_msec()
		var result := generator.generate(WorldGenRequest.create(template, seed_value))
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		if not result.is_ok():
			failed.append("%d (%s)" % [seed_value, "; ".join(result.errors)])
			continue
		var world: GeneratedWorld = result.value
		attempts += world.metrics.attempts
		largest_file = maxi(largest_file, AdventureMapCodec.encode(world.map).size())
		if not world.metrics.within_tolerance:
			unfair.append("%d (%s)" % [seed_value, world.metrics.spread_text()])
		for reason in world.metrics.rejections:
			var kind := _kind(reason)
			reasons[kind] = reasons.get(kind, 0) + 1
	var made := seeds.size() - failed.size()
	print("%-13s seeds %d..%d  failed %d  fair %d of %d  mean attempts %.2f  mean %d ms  max %d ms  largest file %d" % [
			template.id, seeds[0], seeds[-1], failed.size(), made - unfair.size(), seeds.size(),
			float(attempts) / maxi(made, 1), (Time.get_ticks_msec() - started) / seeds.size(), slowest, largest_file])
	for line in failed:
		print("  failed: seed %s" % line)
	for line in unfair:
		print("  unfair: seed %s" % line)
	for kind: String in reasons:
		print("  %3d x %s" % [reasons[kind], kind])
	return failed.size()


## The reason without names and numbers, so that equal ones can be counted.
func _kind(reason: String) -> String:
	return RegEx.create_from_string("'[^']*'|\\b[A-Za-z]\\b(?= |$)|#?\\d+").sub(reason.get_slice(";", 0), "_", true)


func _parse_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		var body := arg.trim_prefix("--")
		out[body.get_slice("=", 0)] = body.substr(body.find("=") + 1) if body.contains("=") else true
	return out


func _seed_range(text: String) -> Array[int]:
	var out: Array[int] = []
	var parts := text.split("..")
	for seed_value in range(parts[0].to_int(), parts[-1].to_int() + 1):
		out.append(seed_value)
	return out
