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


## Noise for a whole map, row-major, 0..1023. Octave i uses lattice `lattice >> i` (at least 1) and weight
## 2^(octaves-1-i), so two octaves weigh 2:1.
static func field(p_seed: int, size: Vector2i, lattice: int, octaves: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size.x * size.y)
	var total_weight := 0
	for i in octaves:
		total_weight += 1 << (octaves - 1 - i)
	for y in size.y:
		for x in size.x:
			var sum := 0
			for i in octaves:
				sum += value(p_seed, Vector2i(x, y), maxi(lattice >> i, 1), i) * (1 << (octaves - 1 - i))
			out[y * size.x + x] = sum / total_weight
	return out
