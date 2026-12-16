extends GutTest
## Property sweep of the shipped presets (docs/design/procedural-battle-maps.md §10; Review Focus 1): for every
## preset x max_footprint {1, 2, 3} x size {SMALL, LARGE} x SEED_COUNT seeds, the result validates, BattleFactory
## builds a state from a minimal two-alliance scenario deployed into the zones, and every hard constraint of the
## preset holds in the metrics, or the fallback was used. The fallback (the skeleton, measured but not checked)
## must still connect the zones and reach every site for every size <= max_footprint. Each preset's fallback rate
## must stay under MAX_FALLBACK_PERCENT.
##
## Every map (fallback included) also keeps the site rules (procedural-battle-maps.md §5.2; M9.1 Review Focus 1-2):
## at least one site, every site's images are sites, site tiles at least `max_footprint + 3` apart, every tile at
## least SitePlacer.deploy_clearance from every zone cell and no reserved cell in a zone. *Flanks* (Review Focus 4)
## keeps exactly 2 routes, none through the core of its centre block (the block's smallest rect inset by
## `rough_depth`: cells that are always barrier), and the core stays impassable; its middle differs across seeds.
##
## SEED_COUNT is cut from the spec's 200 to keep this file within 60 s (progress ruling: the relaxed performance
## budget and the sweep 60 s rule); `tools/mapgen_preview.gd --sweep` runs the full 200 per preset.

const PRESETS_DIR := "res://data/mapgen/presets/"
const BIOME_PATH := "res://data/mapgen/biomes/plains.tres"
const PRESET_IDS: Array[String] = ["open", "chokepoints", "flanks"]
const FOOTPRINTS: Array[int] = [1, 2, 3]
const SIZES: Array[int] = [MapSizeClass.SMALL, MapSizeClass.LARGE]
const SEED_COUNT := 15
const MAX_FALLBACK_PERCENT := 5
## A unit of each footprint edge.
const UNIT_BY_FOOTPRINT := {
	1: "res://data/units/trooper.tres",
	2: "res://data/units/walker.tres",
	3: "res://data/units/titan.tres",
}

var _rules: RulesData = RulesData.load_default()
var _generator := MapGenerator.new(_rules, Pathfinder.new(MovementRulesFactory.new()))
var _biome: MapGenBiome = load(BIOME_PATH)


func test_open_sweep() -> void:
	_sweep("open")


func test_chokepoints_sweep() -> void:
	_sweep("chokepoints")


func test_flanks_sweep() -> void:
	_sweep("flanks")


## Review Focus 4: the flanks middle is shaped per map; its BARRIER cells (the wall the blueprint wrote, so no fill
## or stamp cells) inside the block's largest possible region differ between every two of seeds 1..3 at SMALL,
## max_footprint 2. Read from the successful attempt's steps (`build_attempt`).
func test_flanks_block_differs_across_seeds() -> void:
	var preset: MapGenPreset = load(PRESETS_DIR + "flanks.tres")
	var region := _block_region(preset, MapSizeClass.size_of(MapSizeClass.SMALL))
	var blocks: Array = []
	for seed_value in [1, 2, 3]:
		var request := MapGenRequest.simple(preset, _biome, MapSizeClass.SMALL, 2, seed_value)
		var result := _generator.generate(request)
		var ctx := _generator.build_attempt(request, result.attempt)
		var walls: Array[Vector2i] = []
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				if ctx.canvas.role_at(Vector2i(x, y)) == CellRole.BARRIER:
					walls.append(Vector2i(x, y))
		assert_false(walls.is_empty(), "flanks seed %d: the block has wall cells" % seed_value)
		blocks.append(walls)
	for i in blocks.size():
		for j in range(i + 1, blocks.size()):
			assert_ne(blocks[i], blocks[j], "flanks seeds %d and %d: the centre blocks differ" % [i + 1, j + 1])


# --- helpers ------------------------------------------------------------------------------------

func _sweep(id: String) -> void:
	var preset: MapGenPreset = load(PRESETS_DIR + id + ".tres")
	var runs := 0
	var fallbacks := 0
	var started := Time.get_ticks_msec()
	for size_class in SIZES:
		for footprint in FOOTPRINTS:
			for seed_value in range(1, SEED_COUNT + 1):
				var label := "%s size %d fp %d seed %d" % [id, size_class, footprint, seed_value]
				var result := _generator.generate(MapGenRequest.simple(preset, _biome, size_class, footprint,
						seed_value))
				runs += 1
				assert_not_null(result, label)
				if result == null:
					continue
				assert_eq(result.map.validate(), PackedStringArray(), label)
				_check_battle_builds(result, footprint, label)
				_check_sites(result, footprint, label)
				if id == "flanks":
					_check_flanks_block(result, preset, label)
				if result.used_fallback:
					fallbacks += 1
					assert_true(result.metrics.used_fallback, label)
					_check_reach(result, footprint, "%s (fallback)" % label)
				else:
					_check_hard_constraints(result, preset.constraints_or_default(), footprint, label)
	gut.p("%s: %d runs, %d fallbacks (%.1f %%), %d ms" % [id, runs, fallbacks, 100.0 * fallbacks / runs,
			Time.get_ticks_msec() - started])
	assert_lt(fallbacks * 100, runs * MAX_FALLBACK_PERCENT, "%s: fallback rate %d / %d" % [id, fallbacks, runs])


## Every size up to `footprint` crosses between the zones and reaches every site.
func _check_reach(result: GeneratedBattleMap, footprint: int, label: String) -> void:
	var m := result.metrics
	for s in range(1, footprint + 1):
		assert_true(m.connected.get(s, false), "%s: size %d crosses" % [label, s])
	for i in result.sites.size():
		assert_true(m.site_reachable.get(i, false), "%s: site %d reachable by every size" % [label, i])


func _check_hard_constraints(result: GeneratedBattleMap, c: MapGenConstraints, footprint: int,
		label: String) -> void:
	var m := result.metrics
	_check_reach(result, footprint, label)
	for slot in m.zone_capacity_ok.size():
		assert_true(m.zone_capacity_ok[slot], "%s: zone %d holds its army" % [label, slot])
	assert_eq(m.zone_capacity_ok.size(), 2, label)
	assert_gte(m.routes_small, c.min_routes, "%s: routes for size 1" % label)
	assert_gte(m.routes_large, c.min_routes_large, "%s: routes for size %d" % [label, footprint])
	if c.max_routes > 0:
		assert_lte(m.routes_small, c.max_routes, "%s: at most %d routes" % [label, c.max_routes])
	if c.choke_width != Vector2i.ZERO:
		var counted := m.route_choke_widths.size()
		if c.max_routes > 0:
			counted = mini(counted, c.max_routes)
		for i in counted:
			_in_range(m.route_choke_widths[i], c.choke_width, "%s: route %d choke width" % [label, i])
	assert_gte(m.front_width, c.min_front_width, "%s: front width" % label)
	_in_range(m.open_pct, c.open_pct, "%s: open %%" % label)
	_in_range(m.rough_pct, c.rough_pct, "%s: rough %%" % label)
	_in_range(m.blocking_pct, c.blocking_pct, "%s: blocking %%" % label)
	if c.max_sightline > 0:
		assert_lte(m.max_sightline, c.max_sightline, "%s: sightline" % label)
	if c.contact_turns != Vector2i.ZERO:
		_in_range(m.contact_turns, c.contact_turns, "%s: contact turns" % label)


## The site rules of §5.2 on the returned map.
func _check_sites(result: GeneratedBattleMap, footprint: int, label: String) -> void:
	assert_false(result.sites.is_empty(), "%s: at least one site" % label)
	var symmetry: MapSymmetry = PointSymmetry.new()
	if result.symmetry == MapGenPreset.Symmetry.MIRROR:
		symmetry = MirrorSymmetry.new()
	var size := Vector2i(result.map.width, result.map.height)
	var tiles := {}
	for site in result.sites:
		tiles[site.cell] = true
	var zone_cells := {}
	for zone: Dictionary in result.deploy_zones:
		for cell: Vector2i in zone["cells"]:
			zone_cells[cell] = true
	var clearance := SitePlacer.deploy_clearance_for(footprint)
	var apart := footprint + 3
	for i in result.sites.size():
		var site := result.sites[i]
		for img in symmetry.images(site.cell, size):
			assert_true(tiles.has(img), "%s: the image %s of site %s is a site" % [label, img, site.cell])
		for j in range(i + 1, result.sites.size()):
			var d := _chebyshev(site.cell, result.sites[j].cell)
			assert_true(d >= apart, "%s: sites %s and %s are %d apart (< %d)" % [label, site.cell,
					result.sites[j].cell, d, apart])
		for cell: Vector2i in zone_cells:
			if _chebyshev(site.cell, cell) < clearance:
				fail_test("%s: site %s is within %d of zone cell %s" % [label, site.cell, clearance, cell])
				break
		for cell in site.reserved:
			if zone_cells.has(cell):
				fail_test("%s: site %s reserves zone cell %s" % [label, site.cell, cell])
				break


## Flanks: exactly 2 routes; the block's core is impassable and never on a route; and no west-to-east crossing
## runs through the block's rows (8-connected over passable cells, from the column west of the block's largest
## region to the column east of it, inside the rows of the smallest rect joined with its image): the only ways
## past the block are the two edge lanes.
func _check_flanks_block(result: GeneratedBattleMap, preset: MapGenPreset, label: String) -> void:
	var m := result.metrics
	assert_eq(m.routes_small, 2, "%s: exactly 2 routes" % label)
	var size := Vector2i(result.map.width, result.map.height)
	var core := _block_core(preset, size)
	assert_gte(core.size(), 6, "%s: the block has a core" % label)
	for cell: Vector2i in core:
		if result.map.terrain_at(cell).passable:
			fail_test("%s: block core cell %s is passable" % [label, cell])
			return
	for path: Array in m.route_paths:
		for cell: Vector2i in path:
			if core.has(cell):
				fail_test("%s: a route crosses the block at %s" % [label, cell])
				return
	var rects := _block_rects(preset, size, false)
	var rows := rects[0].merge(rects[1])
	var region := _block_region(preset, size)
	var x_from := maxi(region.position.x - 1, 0)
	var x_to := mini(region.end.x, size.x - 1)
	var crossing := _crossing(result.map, x_from, x_to, rows.position.y, rows.end.y)
	assert_eq(crossing, Vector2i(-1, -1), "%s: a west-east crossing through the block's rows %d..%d reaches %s"
			% [label, rows.position.y, rows.end.y - 1, crossing])


## 8-connected BFS over passable cells in columns x_from..x_to and rows [y_from, y_to): the first cell reached in
## column x_to from column x_from, or (-1, -1).
func _crossing(map: BattleMapDef, x_from: int, x_to: int, y_from: int, y_to: int) -> Vector2i:
	var seen := {}
	var queue: Array[Vector2i] = []
	for y in range(y_from, y_to):
		var start := Vector2i(x_from, y)
		if map.terrain_at(start).passable:
			seen[start] = true
			queue.append(start)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c.x == x_to:
			return c
		for dir in GridMath.DIRECTIONS:
			var n: Vector2i = c + dir
			if n.x < x_from or n.x > x_to or n.y < y_from or n.y >= y_to or seen.has(n):
				continue
			if map.terrain_at(n).passable:
				seen[n] = true
				queue.append(n)
	return Vector2i(-1, -1)


## The flanks centre block's rect (its first barrier rule) in cells at the smallest grow (or the largest), mapped
## as AreaShaper does, and its POINT image: [rect, image].
func _block_rects(preset: MapGenPreset, size: Vector2i, largest: bool) -> Array[Rect2i]:
	var rule: MapGenAreaRule = preset.barriers[0]
	var r := rule.rect_permille
	var dx := size.x * (rule.grow_x.y if largest else rule.grow_x.x) / 1000
	var dy := size.y * (rule.grow_y.y if largest else rule.grow_y.x) / 1000
	var x0 := maxi(size.x * r.position.x / 1000 - dx, 0)
	var x1 := mini(size.x * (r.position.x + r.size.x) / 1000 + dx, size.x)
	var y0 := maxi(size.y * r.position.y / 1000 - dy, 0)
	var y1 := mini(size.y * (r.position.y + r.size.y) / 1000 + dy, size.y)
	return [Rect2i(x0, y0, x1 - x0, y1 - y0), Rect2i(size.x - x1, size.y - y1, x1 - x0, y1 - y0)]


## Every cell the block can ever cover: the largest rect joined with its image, plus `rough_depth` outside.
func _block_region(preset: MapGenPreset, size: Vector2i) -> Rect2i:
	var rects := _block_rects(preset, size, true)
	var d: int = (preset.barriers[0] as MapGenAreaRule).rough_depth
	return rects[0].merge(rects[1]).grow(d).intersection(Rect2i(Vector2i.ZERO, size))


## Cells the roughening can never flip: AreaShaper measures depth against the written area (rect joined with its
## image), so the smallest rect inset by `rough_depth`, joined with its image's inset, is always barrier.
func _block_core(preset: MapGenPreset, size: Vector2i) -> Dictionary:
	var d: int = (preset.barriers[0] as MapGenAreaRule).rough_depth
	var out := {}
	for rect in _block_rects(preset, size, false):
		var inner := rect.grow(-d)
		for y in range(inner.position.y, inner.end.y):
			for x in range(inner.position.x, inner.end.x):
				out[Vector2i(x, y)] = true
	return out


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _in_range(value: int, allowed: Vector2i, label: String) -> void:
	assert_true(value >= allowed.x and value <= allowed.y, "%s %d outside %s" % [label, value, allowed])


## One stack of `footprint` per alliance, auto-deployed into its zone with DeployPacker (front columns first).
func _check_battle_builds(result: GeneratedBattleMap, footprint: int, label: String) -> void:
	var unit: UnitDef = load(UNIT_BY_FOOTPRINT[footprint])
	var map := result.map
	var passable := func(cell: Vector2i) -> bool: return map.terrain_at(cell).passable
	var placements: Array[UnitPlacement] = []
	var alliances: Array[PackedInt32Array] = []
	for slot in result.deploy_zones.size():
		var zone: Dictionary = result.deploy_zones[slot]
		var cells: Array[Vector2i] = []
		cells.assign(zone["cells"])
		var sizes: Array[int] = [footprint]
		var anchors := DeployPacker.pack(cells, passable, sizes, slot == 0)
		assert_eq(anchors.size(), 1, "%s: zone %d fits a %dx%d stack" % [label, slot, footprint, footprint])
		if anchors.is_empty():
			return
		var sides: PackedInt32Array = zone["sides"]
		placements.append(UnitPlacement.create(unit, sides[0], anchors[0]))
		alliances.append(sides)
	var built := BattleFactory.from_scenario(BattleScenarioDef.create(map, placements, alliances), _rules, 1)
	assert_true(built.is_ok(), "%s: %s" % [label, built.errors])
