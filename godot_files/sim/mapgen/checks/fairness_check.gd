class_name FairnessCheck
extends MapCheck
## A guard (§6.3): the two sides' contact costs and objective costs may differ by at most
## `fairness_tolerance`, and their exposure by at most EXPOSURE_TOLERANCE percent. Objective costs are compared by
## symmetry pairing (ruling): site i's cost from slot 0 against the cost of site i's image from slot 1 (a site
## pair under POINT is two images, each nearer one zone); a self-image site compares with itself. Exact symmetry makes every
## spread 0; no repair exists in milestone 9, so a failure means reroll. An unreachable cost (-1) is skipped:
## the connectivity and objective checks own that.

const EXPOSURE_TOLERANCE := 10


func evaluate(metrics: MapMetrics, ctx: MapGenContext) -> Array[MapIssue]:
	var out: Array[MapIssue] = []
	var tolerance := ctx.preset.constraints_or_default().fairness_tolerance
	var sizes := metrics.contact_cost.keys()
	sizes.sort()
	for s: int in sizes:
		var costs: Array = metrics.contact_cost[s]
		if _spread_over(costs, tolerance):
			out.append(_issue(s, "contact cost spread %s for size %d" % [costs, s]))
	var objective_sizes := metrics.objective_costs.keys()
	objective_sizes.sort()
	for s: int in objective_sizes:
		var per_site: Array = metrics.objective_costs[s]
		for i in per_site.size():
			var j := _image_site(ctx, i, per_site.size())
			var pair := [per_site[i][0], per_site[j][1]]
			if _spread_over(pair, tolerance):
				out.append(_issue(s, "site %d from slot 0 vs its image site %d from slot 1: costs %s for size %d"
						% [i, j, pair, s]))
	if metrics.exposure.size() == 2 and absi(metrics.exposure[0] - metrics.exposure[1]) > EXPOSURE_TOLERANCE:
		out.append(_issue(0, "exposure spread %s" % [metrics.exposure]))
	return out


## The index of the site on the image of site i's tile (under the context's symmetry): i itself for a self-image
## site, and also when the image tile is not a site (an unpaired site is judged by its own two costs).
func _image_site(ctx: MapGenContext, i: int, count: int) -> int:
	if ctx.symmetry == null or i >= ctx.sites.size():
		return i
	var tile := ctx.sites[i].cell
	for img in ctx.symmetry.images(tile, ctx.canvas.size):
		if img == tile:
			continue
		for j in mini(ctx.sites.size(), count):
			if ctx.sites[j].cell == img:
				return j
	return i


func _spread_over(costs: Array, tolerance: int) -> bool:
	if costs.size() != 2 or costs[0] == -1 or costs[1] == -1:
		return false
	return absi(costs[0] - costs[1]) > tolerance


func _issue(size: int, message: String) -> MapIssue:
	var none: Array[Vector2i] = []
	return MapIssue.create(&"fairness", MapIssue.REROLL, size, none, message)
