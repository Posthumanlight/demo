class_name FeatureStep
extends MapGenStep
## Step 5 (procedural-battle-maps.md §5.6): ASCII stamps placed with orbit writes.
##
## For each feature, in preset order: `n = random.roll(count.x, count.y)`; then each placement tries up to
## `MAX_TRIES` anchors. Draw order per try: `x = roll(0, W - stamp_w)`, then `y = roll(0, H - stamp_h)` (a stamp
## larger than the map is skipped with no draws). A try is accepted when every non-space stamp cell lands on a FREE
## cell, every orbit image of it is FREE too, no cell of an earlier stamp is hit, and the stamp does not overlap
## its own images (no stamp cell has an image, other than itself, that is also a stamp cell). An accepted stamp
## writes its terrain roles with orbit writes; roles are not changed. Nothing is drawn after an accepted try.

const MAX_TRIES := 20


func run(ctx: MapGenContext) -> void:
	var canvas := ctx.canvas
	var used := {}
	for feature in ctx.preset.features:
		var stamp := feature.stamp
		var sw := stamp.rows[0].length()
		var sh := stamp.rows.size()
		if sw > canvas.size.x or sh > canvas.size.y:
			continue
		var placements := ctx.random.roll(feature.count.x, feature.count.y)
		for _placement in placements:
			for _try in MAX_TRIES:
				var anchor := Vector2i(ctx.random.roll(0, canvas.size.x - sw), ctx.random.roll(0, canvas.size.y - sh))
				if _fits(canvas, stamp, anchor, used):
					_write(canvas, stamp, anchor, used)
					break


func _cells_of(stamp: MapGenStamp, anchor: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in stamp.rows.size():
		var row := stamp.rows[y]
		for x in row.length():
			if row[x] != " ":
				out.append(anchor + Vector2i(x, y))
	return out


func _fits(canvas: MapCanvas, stamp: MapGenStamp, anchor: Vector2i, used: Dictionary) -> bool:
	var cells := _cells_of(stamp, anchor)
	var own := {}
	for cell in cells:
		own[cell] = true
	for cell in cells:
		for img in canvas.symmetry.images(cell, canvas.size):
			if canvas.role_at(img) != CellRole.FREE or used.has(img):
				return false
			if img != cell and own.has(img):
				return false
	return true


func _write(canvas: MapCanvas, stamp: MapGenStamp, anchor: Vector2i, used: Dictionary) -> void:
	for y in stamp.rows.size():
		var row := stamp.rows[y]
		for x in row.length():
			if row[x] == " ":
				continue
			var cell := anchor + Vector2i(x, y)
			canvas.write_terrain(cell, MapGenStamp.LEGEND.find(row[x]))
			for img in canvas.symmetry.images(cell, canvas.size):
				used[img] = true
