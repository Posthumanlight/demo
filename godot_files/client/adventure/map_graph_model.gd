class_name MapGraphModel
extends RefCounted
## An adventure map as a graph, for the global view: what to draw and where, in tiles. Pure data, no scene.

## Region names: line height and room around them, in shares of the map's longer side; letter width in shares of the
## height.
const LABEL_HEIGHT := 0.030
const LABEL_MARGIN := 0.022
const LETTER_WIDTH := 0.55


class MapNode:
	var position := Vector2.ZERO
	var is_city := false
	var region := 0


class Edge:
	## Territory indices, which are also indices into `nodes`.
	var from := 0
	var to := 0
	var is_crossing := false
	## Crossings only: the middle of the corridor, and the strength of its guard (0 = none).
	var via := Vector2.ZERO
	var guard_strength := 0


class RegionLabel:
	var name := ""
	var position := Vector2.ZERO
	## 0 = nobody starts here.
	var start_slot := 0

	func text() -> String:
		return name if start_slot == 0 else "%s\nPlayer %d" % [name, start_slot]


var size := Vector2i.ZERO
## One per territory, in map order.
var nodes: Array[MapNode] = []
var edges: Array[Edge] = []
## One per region, in map order.
var region_labels: Array[RegionLabel] = []


static func from_map(map: AdventureMapDef, rules: AdventureRules) -> MapGraphModel:
	var out := new()
	out.size = map.size
	for i in map.territories.size():
		var item := map.node_of(i)
		var def := rules.object_def(item.def_id)
		var node := MapNode.new()
		node.position = Rect2(item.anchor, def.size).get_center()
		node.is_city = def.category == MapObjectDef.Category.CITY
		node.region = map.territories[i].region
		out.nodes.append(node)
	for link in map.links:
		var edge := Edge.new()
		edge.from = link.a
		edge.to = link.b
		edge.is_crossing = link.is_crossing()
		if link.is_crossing():
			edge.via = Vector2(link.centre) + Vector2(0.5, 0.5)
			edge.guard_strength = map.guard(link.guard_id).strength if link.guard_id != 0 else 0
		out.edges.append(edge)
	var tiles := _tiles_by_region(map)
	for i in map.regions.size():
		var label := RegionLabel.new()
		label.name = map.regions[i].name
		label.start_slot = map.regions[i].start_slot
		var avoid := PackedVector2Array()
		for node in out.nodes:
			if node.region == i:
				avoid.append(node.position)
		for edge in out.edges:
			if edge.is_crossing and i in [out.nodes[edge.from].region, out.nodes[edge.to].region]:
				avoid.append(edge.via)
		out._place_label(label, tiles[i], avoid)
		out.region_labels.append(label)
	return out


## The tiles a region's name covers.
static func label_box(label: RegionLabel, map_size: Vector2i) -> Rect2:
	var line := LABEL_HEIGHT * maxi(map_size.x, map_size.y)
	var box := Vector2(label.text().get_slice("\n", 0).length() * line * LETTER_WIDTH,
			line * label.text().get_slice_count("\n"))
	return Rect2(label.position - box * 0.5, box)


## Puts a region's name on the tile nearest to the region's middle where it covers no node and no guard's number, as
## far as there is one.
func _place_label(label: RegionLabel, tiles: PackedVector2Array, avoid: PackedVector2Array) -> void:
	var middle := Vector2.ZERO
	for at in tiles:
		middle += at / tiles.size()
	label.position = middle
	var half := label_box(label, size).size * 0.5 + Vector2.ONE * LABEL_MARGIN * maxi(size.x, size.y)
	var best_cost := INF
	for at in tiles:
		var cost := at.distance_to(middle)
		for other in avoid:
			var gap := ((other - at).abs() / half)
			cost += 1000.0 * maxf(1.0 - maxf(gap.x, gap.y), 0.0)
		if cost < best_cost:
			best_cost = cost
			label.position = at


## The tiles of each region, as points in their middles.
static func _tiles_by_region(map: AdventureMapDef) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for region in map.regions:
		out.append(PackedVector2Array())
	for tile in map.territory.size():
		if map.territory[tile] != AdventureMapDef.NO_TERRITORY:
			out[map.territories[map.territory[tile]].region].append(
					Vector2(tile % map.size.x + 0.5, tile / map.size.x + 0.5))
	return out
