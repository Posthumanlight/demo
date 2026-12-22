class_name LayoutStep
extends WorldGenStep
## Rolls the node counts, computes the map's size and puts each region's seat on the map: the template's rough places,
## turned or mirrored as a whole and moved a little.


func run(ctx: WorldGenContext) -> void:
	_roll_nodes(ctx)
	var land := 0
	for plan in ctx.region_plans:
		land += plan.spec.land(plan.node_count, ctx.tuning)
	ctx.set_size(Vector2i.ONE * ctx.tuning.map_side(land))
	var orientation := ctx.random.roll(0, 7)
	var frame := ctx.tuning.frame
	for plan in ctx.region_plans:
		var place := _turned(plan.spec.at, orientation)
		for axis in 2:
			var jittered := place[axis] + ctx.random.roll(-ctx.tuning.jitter_pct, ctx.tuning.jitter_pct)
			plan.seat[axis] = frame + clampi(jittered, 0, 100) * (ctx.size[axis] - 1 - 2 * frame) / 100


## Start regions share one roll, so every player gets the same number of nodes.
func _roll_nodes(ctx: WorldGenContext) -> void:
	var start_count := -1
	for spec in ctx.template.regions:
		var plan := RegionPlan.new()
		plan.spec = spec
		plan.node_count = ctx.random.roll(spec.nodes.x, spec.nodes.y)
		if spec.is_start():
			start_count = plan.node_count if start_count < 0 else start_count
			plan.node_count = start_count
		ctx.region_plans.append(plan)


## One of the 8 ways to turn and mirror a square; places are in percent.
static func _turned(place: Vector2i, orientation: int) -> Vector2i:
	var out := place
	if orientation & 1:
		out.x = 100 - out.x
	if orientation & 2:
		out.y = 100 - out.y
	return Vector2i(out.y, out.x) if orientation & 4 else out
