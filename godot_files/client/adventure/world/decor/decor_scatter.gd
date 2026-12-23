class_name DecorScatter
extends RefCounted
## Decides where trees, bushes, rocks and ruins stand on the world map (docs/strategic design/world-map-view.md §4). Pure,
## and worked out from the map's seed and the tile alone: the same for everybody, and the same however the map is cut into
## chunks. Nothing stands on roads, crossings, footprints, visit tiles or guards.

## Salts of the hash: one per rule on a tile for "does it grow, and how many", and one per single prop.
const RULE_SALT := 1700
const PROP_SALT := 1800
const PROPS_PER_RULE := 16
## Distance of the props from the middle of their tile. Those at the edge leave the middle to armies.
const AT_THE_EDGE := Vector2(0.32, 0.40)
const ANYWHERE := Vector2(0.16, 0.36)
const ALONE := Vector2(0.0, 0.30)

var _map: AdventureMapDef
## The decoration rules of each entry of the map's terrain palette.
var _rules: Array[Array] = []
var _reserved := PackedByteArray()


func _init(map: AdventureMapDef, rules: AdventureRules, style: WorldStyle) -> void:
	_map = map
	for id in map.terrain_ids:
		_rules.append(style.look_for(id).decor)
	_reserved.resize(map.size.x * map.size.y)
	for item in map.objects:
		var def := rules.object_def(item.def_id)
		_reserve(def.entrance_cell(item.anchor))
		for y in def.size.y:
			for x in def.size.x:
				_reserve(item.anchor + Vector2i(x, y))
	for guard in map.guards:
		_reserve(guard.cell)
	for link in map.links:
		for cell in link.cells:
			_reserve(cell)


## Prop id -> Array[Transform3D] for the tiles in `area` (cut to the map). A prop's size is its transform's scale.
func place(area: Rect2i) -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	var inside := area.intersection(Rect2i(Vector2i.ZERO, _map.size))
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			var tile := y * _map.size.x + x
			var rules: Array = _rules[_map.terrain[tile]]
			if _reserved[tile] == 1 or rules.is_empty():
				continue
			for i in rules.size():
				_grow(out, Vector2i(x, y), rules[i], i)
	return out


## No prop on this map is higher.
func tallest() -> float:
	var out := 0.0
	for rules in _rules:
		for rule: DecorRule in rules:
			out = maxf(out, rule.height.y)
	return out


func _grow(out: Dictionary[StringName, Array], cell: Vector2i, rule: DecorRule, index: int) -> void:
	var dice := IntNoise.hash3(_map.seed, cell.x, cell.y, RULE_SALT + index)
	if dice % 100 >= rule.chance_pct:
		return
	var count := rule.count.x + (dice / 100) % (rule.count.y - rule.count.x + 1)
	if not out.has(rule.prop):
		out[rule.prop] = [] as Array[Transform3D]
	var turn := _share(dice, 20) * TAU
	for i in count:
		out[rule.prop].append(_stand(cell, rule, turn + i * TAU / count, count,
				IntNoise.hash3(_map.seed, cell.x, cell.y, PROP_SALT + index * PROPS_PER_RULE + i)))


## Props of one tile stand around its middle, so that they don't grow into each other.
func _stand(cell: Vector2i, rule: DecorRule, direction: float, count: int, dice: int) -> Transform3D:
	var reach := AT_THE_EDGE if rule.near_edge else (ALONE if count == 1 else ANYWHERE)
	var distance := lerpf(reach.x, reach.y, _share(dice, 0))
	var height := lerpf(rule.height.x, rule.height.y, _share(dice, 10))
	var facing := Basis(Vector3.UP, _share(dice, 20) * TAU).scaled(Vector3.ONE * height)
	return Transform3D(facing, Vector3(cell.x + 0.5 + cos(direction) * distance, 0.0,
			cell.y + 0.5 + sin(direction) * distance) * BoardCoords.CELL_SIZE)


func _reserve(cell: Vector2i) -> void:
	if _map.in_bounds(cell):
		_reserved[_map.index(cell)] = 1


## 10 bits of a hash as a share from 0 to 1.
static func _share(dice: int, from_bit: int) -> float:
	return ((dice >> from_bit) & 1023) / 1023.0
