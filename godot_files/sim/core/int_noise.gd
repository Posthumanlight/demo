class_name IntNoise
extends RefCounted
## Integer value noise (procedural-battle-maps.md §5.4): hashed lattice corners, bilinear interpolation in
## fixed point (x1024). No floats, so every platform produces the same field.

const FIXED := 1024
const MAX_VALUE := 1023


## Hash of a lattice point as a non-negative 30-bit integer.
static func hash3(p_seed: int, x: int, y: int, salt: int) -> int:
	var h := MapGenRandom.mix64(p_seed + MapGenRandom.GOLDEN)
	h = MapGenRandom.mix64(h + x)
	h = MapGenRandom.mix64(h + y)
	h = MapGenRandom.mix64(h + salt)
	return h & 0x3FFFFFFF


## Noise at a cell, 0..1023. `lattice` is the distance between lattice points in cells, `octave` salts the hash.
static func value(p_seed: int, cell: Vector2i, lattice: int, octave: int) -> int:
	var step := maxi(lattice, 1)
	var lx := cell.x / step
	var ly := cell.y / step
	var fx := (cell.x % step) * FIXED / step
	var fy := (cell.y % step) * FIXED / step
	var c00 := hash3(p_seed, lx, ly, octave) % FIXED
	var c10 := hash3(p_seed, lx + 1, ly, octave) % FIXED
	var c01 := hash3(p_seed, lx, ly + 1, octave) % FIXED
	var c11 := hash3(p_seed, lx + 1, ly + 1, octave) % FIXED
	var top := c00 * (FIXED - fx) + c10 * fx
	var bottom := c01 * (FIXED - fx) + c11 * fx
	return (top * (FIXED - fy) + bottom * fy) / (FIXED * FIXED)


## Noise for a whole map, row-major, 0..1023: per cell the weighted mean of `value` over the octaves. Octave i uses
## lattice `lattice >> i` (at least 1) and weight 2^(octaves-1-i), so two octaves weigh 2:1. Each lattice corner is
## hashed once, not once per cell, so whole adventure maps stay cheap.
static func field(p_seed: int, size: Vector2i, lattice: int, octaves: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size.x * size.y)
	var total_weight := 0
	for i in octaves:
		var weight := 1 << (octaves - 1 - i)
		total_weight += weight
		_add_octave(out, p_seed, size, maxi(lattice >> i, 1), i, weight)
	for i in out.size():
		out[i] /= total_weight
	return out


## Adds `weight` times the octave's `value` of every cell.
static func _add_octave(out: PackedInt32Array, p_seed: int, size: Vector2i, step: int, octave: int,
		weight: int) -> void:
	var columns := (size.x - 1) / step + 2
	var upper := PackedInt32Array()
	var lower := _corner_row(p_seed, columns, 0, octave)
	var i := 0
	for y in size.y:
		var fy := (y % step) * FIXED / step
		if y % step == 0:
			upper = lower
			lower = _corner_row(p_seed, columns, y / step + 1, octave)
		for x in size.x:
			var lx := x / step
			var fx := (x % step) * FIXED / step
			var top := upper[lx] * (FIXED - fx) + upper[lx + 1] * fx
			var bottom := lower[lx] * (FIXED - fx) + lower[lx + 1] * fx
			out[i] += (top * (FIXED - fy) + bottom * fy) / (FIXED * FIXED) * weight
			i += 1


static func _corner_row(p_seed: int, columns: int, ly: int, octave: int) -> PackedInt32Array:
	var row := PackedInt32Array()
	for lx in columns:
		row.append(hash3(p_seed, lx, ly, octave) % FIXED)
	return row
