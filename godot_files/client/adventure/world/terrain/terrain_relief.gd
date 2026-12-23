class_name TerrainRelief
extends RefCounted
## The heights of an adventure map (world-map-view.md §4): 0 everywhere but on mountains, which rise towards the middle
## of a ridge with peaks and saddles. Pure, worked out once per map; the mesh and the picking both read it.
##
## Heights are kept on a lattice of STEPS points per tile, between which they follow the triangles of TerrainMesher. The
## land goes on for MARGIN tiles beyond the map: those tiles copy the nearest one on the map's edge.

const STEPS := 4
const MARGIN := 4
const MAX_HEIGHT := 3.4
## Rise per tile away from the foot of a mountain, before the ruggedness.
const SLOPE := 2.2
## The noise a mountain's height is multiplied by: its lowest and highest value, and the tiles between two peaks.
const RUGGED_MIN := 0.4
const RUGGED_MAX := 1.8
const PEAK_SPACING := 1.5

## Tiles including the margin.
var _size := Vector2i.ZERO
var _raised := PackedByteArray()
## Lattice points per row.
var _stride := 0
var _heights := PackedFloat32Array()


static func of(map: AdventureMapDef, style: WorldStyle) -> TerrainRelief:
	var out := new()
	out._find_mountains(map, style)
	out._raise(map.size, map.seed)
	return out


func is_flat(cell: Vector2i) -> bool:
	var x := cell.x + MARGIN
	var y := cell.y + MARGIN
	return x < 0 or y < 0 or x >= _size.x or y >= _size.y or _raised[y * _size.x + x] == 0


## Height at a point in tiles; 0 beyond the margin.
func height_at(point: Vector2) -> float:
	var at := (point + Vector2(MARGIN, MARGIN)) * STEPS
	if at.x < 0.0 or at.y < 0.0 or at.x > _size.x * STEPS or at.y > _size.y * STEPS:
		return 0.0
	var x := mini(int(at.x), _size.x * STEPS - 1)
	var y := mini(int(at.y), _size.y * STEPS - 1)
	var fx := at.x - x
	var fy := at.y - y
	var i := y * _stride + x
	var right := _heights[i + 1]
	var below := _heights[i + _stride]
	if fx + fy <= 1.0:
		return _heights[i] + (right - _heights[i]) * fx + (below - _heights[i]) * fy
	var far := _heights[i + _stride + 1]
	return far + (below - far) * (1.0 - fx) + (right - far) * (1.0 - fy)


## Height of a lattice point, counted in 1/STEPS tiles from the map's top left corner. It must lie within the margin.
func lattice_height(x: int, y: int) -> float:
	return _heights[(y + MARGIN * STEPS) * _stride + x + MARGIN * STEPS]


## The lowest of a lattice point and the 8 around it; 0 at the end of the margin.
func lowest_around(x: int, y: int) -> float:
	var column := x + MARGIN * STEPS
	var row := y + MARGIN * STEPS
	if column < 1 or row < 1 or column >= _stride - 1 or row >= _size.y * STEPS:
		return 0.0
	var i := row * _stride + column
	var above := i - _stride
	var below := i + _stride
	return minf(minf(minf(minf(_heights[above - 1], _heights[above]), minf(_heights[above + 1], _heights[i - 1])),
			minf(minf(_heights[i], _heights[i + 1]), minf(_heights[below - 1], _heights[below]))), _heights[below + 1])


func _find_mountains(map: AdventureMapDef, style: WorldStyle) -> void:
	_size = map.size + Vector2i(MARGIN, MARGIN) * 2
	_stride = _size.x * STEPS + 1
	_heights.resize(_stride * (_size.y * STEPS + 1))
	_raised.resize(_size.x * _size.y)
	var is_mountain := PackedByteArray()
	for id in map.terrain_ids:
		is_mountain.append(int(style.look_for(id).shape == TerrainLook.Shape.MOUNTAIN))
	for y in _size.y:
		var row := clampi(y - MARGIN, 0, map.size.y - 1) * map.size.x
		for x in _size.x:
			_raised[y * _size.x + x] = is_mountain[map.terrain[row + clampi(x - MARGIN, 0, map.size.x - 1)]]


func _raise(map_size: Vector2i, map_seed: int) -> void:
	var depth := TileDepth.inside(_size, _raised)
	var width := _size.x
	var noise := FastNoiseLite.new()
	noise.seed = map_seed & 0x7FFFFFFF
	noise.frequency = 1.0 / PEAK_SPACING
	noise.fractal_octaves = 2
	# Tiles of mountain to the north of each tile, for the height rule.
	var behind := PackedInt32Array()
	behind.resize(_raised.size())
	for ty in _size.y:
		for tx in width:
			var tile := ty * width + tx
			if _raised[tile] == 0:
				continue
			if ty > 0 and _raised[tile - width] == 1:
				behind[tile] = behind[tile - width] + 1
			var west := tx > 0 and _raised[tile - 1] == 1
			var north := ty > 0 and _raised[tile - width] == 1
			var corner := west and north and _raised[tile - width - 1] == 1
			for sy in STEPS:
				if sy == 0 and not north:
					continue  # touches land that stays flat
				# The two rows of tile centres around the point, and how far it is from the first to the second.
				var row := maxi(ty - (1 if sy * 2 < STEPS else 0), 0) * width
				var next_row := mini(ty + (0 if sy * 2 < STEPS else 1), _size.y - 1) * width
				var fy := fposmod(sy / float(STEPS) + 0.5, 1.0)
				for sx in STEPS:
					if sx == 0 and (not west or (sy == 0 and not corner)):
						continue
					var column := maxi(tx - (1 if sx * 2 < STEPS else 0), 0)
					var next_column := mini(tx + (0 if sx * 2 < STEPS else 1), width - 1)
					var fx := fposmod(sx / float(STEPS) + 0.5, 1.0)
					var foot := lerpf(lerpf(depth[row + column], depth[row + next_column], fx),
							lerpf(depth[next_row + column], depth[next_row + next_column], fx), fy) - 0.5
					if foot <= 0.0:
						continue
					var px := tx + sx / float(STEPS) - MARGIN
					var py := ty + sy / float(STEPS) - MARGIN
					var rugged := clampf(remap(noise.get_noise_2d(px, py), -0.5, 0.5, RUGGED_MIN, RUGGED_MAX),
							RUGGED_MIN, RUGGED_MAX)
					# A point between two columns of tiles has the ground of both behind it.
					var hidden := behind[tile] if sx > 0 else mini(behind[tile], behind[tile - 1])
					var highest := minf(MAX_HEIGHT, WorldScale.max_height(hidden + sy / float(STEPS)))
					# Beyond the map the land sinks to the ground, so that its end is not a cliff.
					var beyond := maxf(maxf(-px, px - map_size.x), maxf(-py, py - map_size.y))
					var rim := clampf(1.0 - beyond / MARGIN, 0.0, 1.0)
					_heights[(ty * STEPS + sy) * _stride + tx * STEPS + sx] = minf(SLOPE * foot * rugged, highest) * rim
