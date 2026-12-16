class_name SkeletonFillStep
extends MapGenStep
## The fallback map's terrain (procedural-battle-maps.md §7, progress ruling): after Frame, Blueprint and Lane,
## BARRIER cells become HIGH_OBSTACLE and every other cell OPEN. No noise, features or cleanup, and no random
## draws. Connected by construction: the lanes cross every barrier through their gaps.


func run(ctx: MapGenContext) -> void:
	var canvas := ctx.canvas
	for rep in canvas.representatives():
		var blocked := canvas.role_at(rep) == CellRole.BARRIER
		canvas.write_terrain(rep, TerrainRole.HIGH_OBSTACLE if blocked else TerrainRole.OPEN)
