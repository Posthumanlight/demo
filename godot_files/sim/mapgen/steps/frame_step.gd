class_name FrameStep
extends MapGenStep
## Step 1 (procedural-battle-maps.md §5.1): the map size, the symmetry, the empty canvas, the two deploy zones,
## the lane count and the zone exits.
##
## Slot 0 is a band of `depth_for(...)` columns on the west edge, full height. It is written as DEPLOY through
## orbit writes, so slot 1 is its image on the east edge. Slot 0's exits sit on the zone's inner column at rows
## `lanes.row(i, lane_count, H)` (by default `(i * 2 + 1) * H / (2 * lane_count)`, or the preset's
## `lanes.lateral`); slot 1's exits are their images.


func run(ctx: MapGenContext) -> void:
	var size := MapSizeClass.size_of(ctx.request.size_class)
	if ctx.preset.symmetry == MapGenPreset.Symmetry.MIRROR:
		ctx.symmetry = MirrorSymmetry.new()
	else:
		ctx.symmetry = PointSymmetry.new()
	ctx.canvas = MapCanvas.new(size, ctx.symmetry)

	var largest_area := 0
	for area in ctx.request.deploy_area:
		largest_area = maxi(largest_area, area)
	var depth := depth_for(size, ctx.preset.deploy_depth, ctx.request.max_footprint, largest_area)
	var west: Array[Vector2i] = []
	for y in size.y:
		for x in depth:
			var cell := Vector2i(x, y)
			west.append(cell)
			ctx.canvas.write_role(cell, CellRole.DEPLOY)
	var east: Array[Vector2i] = []
	for y in size.y:
		for x in range(size.x - depth, size.x):
			var cell := Vector2i(x, y)
			if ctx.canvas.role_at(cell) == CellRole.DEPLOY:
				east.append(cell)
	ctx.zones = [west, east]

	var lanes := ctx.preset.lanes_or_default()
	ctx.lane_count = ctx.random.roll(lanes.count.x, lanes.count.y)
	var exits_west: Array[Vector2i] = []
	var exits_east: Array[Vector2i] = []
	for i in ctx.lane_count:
		var exit := Vector2i(depth - 1, lanes.row(i, ctx.lane_count, size.y))
		exits_west.append(exit)
		exits_east.append(_image_in_other_zone(ctx, exit))
	ctx.exits = [exits_west, exits_east]


## The zone depth in columns (procedural-battle-maps.md §5.1): `max(deploy_depth, max_footprint,
## ceil(CAPACITY_PERCENT × largest alliance deploy area / (100 × H)))`, so the full-height band already holds the
## capacity check's 150 % before any repair. Clamped to `(W − 1) / 2 − 1` (DeepenZoneRepair's bound), so the
## zones never meet: an army still too big for that fails the capacity check, the generator falls back, and
## GeneratedScenarioBuilder.build reports that the army does not fit.
static func depth_for(size: Vector2i, deploy_depth: int, max_footprint: int, largest_area: int) -> int:
	var needed := 100 * size.y
	var from_capacity := (MapMeasurer.CAPACITY_PERCENT * largest_area + needed - 1) / needed
	var depth := maxi(maxi(deploy_depth, max_footprint), from_capacity)
	return mini(depth, (size.x - 1) / 2 - 1)


## The cell's image on the far side (the cell itself when it is its own image).
static func _image_in_other_zone(ctx: MapGenContext, cell: Vector2i) -> Vector2i:
	for img in ctx.symmetry.images(cell, ctx.canvas.size):
		if img != cell:
			return img
	return cell
