class_name RegionStep
extends WorldGenStep
## Divides the map inside its edge among the regions, in proportion to the land each needs.

const NOISE_SALT := 1
const NOISE_LATTICE := 12
## A region squeezed below this part of the land it needs (in percent) can't hold its territories.
const MIN_SHARE_PCT := 60


func run(ctx: WorldGenContext) -> void:
	var open := ctx.layer(0)
	var inside := Rect2i(Vector2i.ZERO, ctx.size).grow(-ctx.tuning.frame)
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			open[y * ctx.size.x + x] = 1
	var seeds := PackedInt32Array()
	var targets := PackedInt32Array()
	for plan in ctx.region_plans:
		seeds.append(ctx.index(plan.seat))
		targets.append(plan.spec.land(plan.node_count, ctx.tuning))
	ctx.region_of = BalancedGrowth.grow(ctx.size, open, seeds, targets, ctx.noise(NOISE_SALT, NOISE_LATTICE))
	_check(ctx)


func _check(ctx: WorldGenContext) -> void:
	for i in ctx.region_plans.size():
		var plan := ctx.region_plans[i]
		if ctx.region_of.count(i) * 100 < plan.spec.land(plan.node_count, ctx.tuning) * MIN_SHARE_PCT:
			ctx.fail("region '%s' has no room" % plan.spec.id)
			return
	var contacts := AdventureMapGraph.contacts(ctx.size, ctx.region_of)
	for link in ctx.template.connections:
		if not contacts.has(Vector2i(mini(link.from, link.to), maxi(link.from, link.to))):
			ctx.fail("regions '%s' and '%s' are connected but don't touch"
					% [ctx.region_plans[link.from].spec.id, ctx.region_plans[link.to].spec.id])
			return
