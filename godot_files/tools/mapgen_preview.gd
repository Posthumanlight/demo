extends SceneTree
## Prints generated battle maps and their metrics (docs/design/procedural-battle-maps.md §10).
## Run from the repo root:
##   godot --headless --path godot_files -s res://tools/mapgen_preview.gd -- --preset=chokepoints --seeds=1..3
## Arguments (after `--`):
##   --preset=<id>          a file in data/mapgen/presets/ (default: every preset)
##   --seeds=a..b           inclusive seed range (default 1..3, or 1..200 with --sweep)
##   --size=small|medium|large       size class, or a comma list (default small)
##   --footprint=1..3       max_footprint, or a comma list (default 2)
##   --sweep                no maps: per preset, size and footprint, the fallback rate, attempts, skipped site
##                          picks, maps without sites, centre fallback sites and timing
## Maps use the shared overlay (GeneratedBattleMap.preview_rows): `1`/`2` deploy zones, `A`.. objective sites.

const PRESETS_DIR := "res://data/mapgen/presets/"
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"
const SIZE_NAMES := {"small": MapSizeClass.SMALL, "medium": MapSizeClass.MEDIUM, "large": MapSizeClass.LARGE}


func _init() -> void:
	var args := _parse_args()
	var sweep: bool = args.has("sweep")
	var seeds := _seed_range(String(args.get("seeds", "1..200" if sweep else "1..3")))
	var sizes := _list(String(args.get("size", "small")), func(s: String) -> int: return SIZE_NAMES.get(s, -1))
	var footprints := _list(String(args.get("footprint", "2")), func(s: String) -> int: return s.to_int())
	var preset_ids := PackedStringArray()
	if args.has("preset"):
		preset_ids.append(String(args["preset"]))
	else:
		for file in DirAccess.get_files_at(PRESETS_DIR):
			if file.ends_with(".tres"):
				preset_ids.append(file.get_basename())
		preset_ids.sort()
	var problems := _check_args(seeds, sizes, footprints, preset_ids)
	if not problems.is_empty():
		printerr("mapgen_preview: %s" % "; ".join(problems))
		quit(1)
		return
	var rules := RulesData.load_default()
	var generator := MapGenerator.new(rules, Pathfinder.new(MovementRulesFactory.new()))
	var biome: MapGenBiome = load(BIOME_PATH)
	for id in preset_ids:
		var preset: MapGenPreset = load(PRESETS_DIR + id + ".tres")
		for size_class in sizes:
			for footprint in footprints:
				if sweep:
					_sweep(generator, preset, biome, size_class, footprint, seeds)
				else:
					_show(generator, preset, biome, size_class, footprint, seeds)
	quit(0)


func _show(generator: MapGenerator, preset: MapGenPreset, biome: MapGenBiome, size_class: int, footprint: int,
		seeds: Array[int]) -> void:
	for seed_value in seeds:
		var result := generator.generate(MapGenRequest.simple(preset, biome, size_class, footprint, seed_value))
		print("== %s  size %s  footprint %d  seed %d  attempt %d%s" % [preset.id, _size_name(size_class),
				footprint, seed_value, result.attempt, "  FALLBACK" if result.used_fallback else ""])
		for row in result.preview_rows():
			print(row)
		print(JSON.stringify(result.metrics.to_dict()))
		print("")


func _sweep(generator: MapGenerator, preset: MapGenPreset, biome: MapGenBiome, size_class: int, footprint: int,
		seeds: Array[int]) -> void:
	var fallbacks := 0
	var attempts := 0
	var repaired := 0
	var slowest := 0
	var skipped := 0
	var no_sites := 0
	var centre_fallbacks := 0
	var fallback_seeds := PackedStringArray()
	var started := Time.get_ticks_msec()
	for seed_value in seeds:
		var t0 := Time.get_ticks_msec()
		var result := generator.generate(MapGenRequest.simple(preset, biome, size_class, footprint, seed_value))
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		attempts += result.metrics.attempts
		skipped += result.metrics.skipped_site_picks
		if result.sites.is_empty():
			no_sites += 1
		if result.metrics.centre_fallback_site:
			centre_fallbacks += 1
		if not result.metrics.repairs.is_empty():
			repaired += 1
		if result.used_fallback:
			fallbacks += 1
			fallback_seeds.append(str(seed_value))
	var elapsed := Time.get_ticks_msec() - started
	var n := seeds.size()
	print(("%-12s %-6s fp %d  seeds %d  fallback %d (%.1f %%)  repaired %d  mean attempts %.2f  skipped picks %d"
			+ "  no sites %d  centre fallback %d  mean %d ms  max %d ms%s")
			% [preset.id, _size_name(size_class), footprint, n, fallbacks, 100.0 * fallbacks / n, repaired,
			float(attempts) / n, skipped, no_sites, centre_fallbacks, elapsed / n, slowest,
			("  fallback seeds: " + ",".join(fallback_seeds)) if fallbacks > 0 else ""])


func _parse_args() -> Dictionary:
	var raw := OS.get_cmdline_user_args()
	if raw.is_empty():
		raw = OS.get_cmdline_args()
	var out := {}
	for arg in raw:
		if not arg.begins_with("--"):
			continue
		var body := arg.substr(2)
		var eq := body.find("=")
		if eq == -1:
			out[body] = true
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out


func _seed_range(text: String) -> Array[int]:
	var out: Array[int] = []
	var parts := text.split("..")
	var lo := parts[0].to_int()
	var hi := parts[1].to_int() if parts.size() > 1 else lo
	for s in range(lo, hi + 1):
		out.append(s)
	return out


func _list(text: String, parse: Callable) -> Array[int]:
	var out: Array[int] = []
	for part in text.split(","):
		out.append(parse.call(part.strip_edges()))
	return out


func _check_args(seeds: Array[int], sizes: Array[int], footprints: Array[int],
		preset_ids: PackedStringArray) -> PackedStringArray:
	var problems := PackedStringArray()
	if seeds.is_empty():
		problems.append("--seeds must be a range a..b with a <= b")
	for s in sizes:
		if not MapSizeClass.is_valid(s):
			problems.append("--size must be small, medium or large")
	for f in footprints:
		if f < 1 or f > 3:
			problems.append("--footprint must be 1..3")
	for id in preset_ids:
		if not ResourceLoader.exists(PRESETS_DIR + id + ".tres"):
			problems.append("no preset '%s' in %s" % [id, PRESETS_DIR])
	return problems


func _size_name(size_class: int) -> String:
	for name: String in SIZE_NAMES:
		if SIZE_NAMES[name] == size_class:
			return name
	return str(size_class)
