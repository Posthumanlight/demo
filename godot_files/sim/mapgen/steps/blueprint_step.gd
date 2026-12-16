class_name BlueprintStep
extends MapGenStep
## Step 2 (procedural-battle-maps.md §5.2): the keep-open and barrier areas and the objective sites.
##
## Area rules are shaped by AreaShaper (permille rect, optional grow and rough outline; keep-open rules first, then
## barriers, `index` counts across both). The cells are written with orbit writes, and only over FREE cells
## (DEPLOY and OBJECTIVE are never overwritten).
##
## Sites: the preset's area slots (not `on_lane`) are placed by SitePlacer after the barriers (§5.2); `on_lane`
## slots wait for LaneStep. A site tile and the square of side `max_footprint + 2` around it (clipped to the map)
## become OBJECTIVE, which overrides KEEP_OPEN but never DEPLOY or BARRIER (SitePlacer.add_sites; a slot's
## candidates keep their squares barrier-free anyway).


func run(ctx: MapGenContext) -> void:
	var index := 0
	for rule in ctx.preset.keep_open:
		_write_area(ctx, rule, index, CellRole.KEEP_OPEN)
		index += 1
	for rule in ctx.preset.barriers:
		_write_area(ctx, rule, index, CellRole.BARRIER)
		index += 1
	ctx.sites.clear()
	ctx.skipped_site_picks = 0
	ctx.centre_fallback_site = false
	var area_slots: Array[MapGenObjectiveSlot] = []
	for slot in ctx.preset.objectives:
		if not slot.on_lane:
			area_slots.append(slot)
	SitePlacer.place(ctx, area_slots)


static func _write_area(ctx: MapGenContext, rule: MapGenAreaRule, index: int, role: int) -> void:
	for cell in AreaShaper.cells(ctx, rule, index):
		for img in ctx.canvas.symmetry.images(cell, ctx.canvas.size):
			if ctx.canvas.role_at(img) == CellRole.FREE:
				ctx.canvas.write_role(img, role)
