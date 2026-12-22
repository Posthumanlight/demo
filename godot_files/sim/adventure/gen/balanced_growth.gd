class_name BalancedGrowth
extends RefCounted
## Divides land among seeds in the proportion of their targets. All areas spread from their seeds at the same pace and
## every tile goes to the first to arrive; then the land is divided again, with areas that came out too large starting
## later, until the shares fit. Areas are always connected by orthogonal steps. Noise makes the borders irregular.

const NONE := 255
## Cost of spreading by one tile: STEP + noise / NOISE_DIVISOR (0..15).
const STEP := 10
const NOISE_DIVISOR := 64
const MAX_ROUNDS := 16
## Good enough: every area within this many per mille of its share.
const TOLERANCE := 50

## Larger than any step cost.
const _RING := 32


## `open`: 1 where land can be claimed. `seeds`: tile indices, at most 255. `noise`: 0..1023 per tile. Returns the seed
## index that owns each tile; NONE = not open or out of reach.
static func grow(size: Vector2i, open: PackedByteArray, seeds: PackedInt32Array, targets: PackedInt32Array,
		noise: PackedInt32Array) -> PackedByteArray:
	var shares := _shares(open.count(1), targets)
	var delays := PackedInt32Array()
	delays.resize(seeds.size())
	var best := PackedByteArray()
	var best_error := -1
	for growth_round in MAX_ROUNDS:
		var owner := _spread(size, open, seeds, delays, noise)
		var error := 0
		for i in seeds.size():
			var claimed := owner.count(i)
			var excess := claimed - shares[i]
			# An area swallowed by its neighbours is worse than any uneven division.
			error = maxi(error, 1000000 if claimed == 0 else absi(excess) * 1000 / shares[i])
			# Moving a border by one tile moves about one side length of land; half of that, so the rounds settle.
			delays[i] += excess * STEP / (2 * _root(shares[i]))
		if best_error < 0 or error < best_error:
			best_error = error
			best = owner
		if error <= TOLERANCE:
			break
		_start_at_zero(delays)
	return best


## Tiles each seed should get.
static func _shares(tiles: int, targets: PackedInt32Array) -> PackedInt32Array:
	var sum := 0
	for target in targets:
		sum += target
	var out := PackedInt32Array()
	for target in targets:
		out.append(maxi(tiles * target / maxi(sum, 1), 1))
	return out


static func _start_at_zero(delays: PackedInt32Array) -> void:
	var earliest := delays[0]
	for delay in delays:
		earliest = mini(earliest, delay)
	for i in delays.size():
		delays[i] -= earliest


## Every tile goes to the area that reaches it first when area i starts at `delays[i]` (a ring of buckets, like
## TileSearch; entries are tile * 256 + area).
static func _spread(size: Vector2i, open: PackedByteArray, seeds: PackedInt32Array, delays: PackedInt32Array,
		noise: PackedInt32Array) -> PackedByteArray:
	var owner := PackedByteArray()
	owner.resize(open.size())
	owner.fill(NONE)
	var ring: Array[PackedInt32Array] = []
	for i in _RING:
		ring.append(PackedInt32Array())
	var width := size.x
	var tiles := open.size()
	var not_started := seeds.size()
	var waiting := 0
	var at := 0
	while waiting > 0 or not_started > 0:
		var bucket := ring[at % _RING]
		ring[at % _RING] = PackedInt32Array()
		waiting -= bucket.size()
		if not_started > 0:
			for i in seeds.size():
				if delays[i] == at:
					bucket.append((seeds[i] << 8) | i)
					not_started -= 1
		for entry in bucket:
			var tile := entry >> 8
			if owner[tile] != NONE:
				continue
			var area := entry & 255
			owner[tile] = area
			var x := tile % width
			if x > 0 and open[tile - 1] == 1 and owner[tile - 1] == NONE:
				ring[(at + STEP + noise[tile - 1] / NOISE_DIVISOR) % _RING].append(((tile - 1) << 8) | area)
				waiting += 1
			if x < width - 1 and open[tile + 1] == 1 and owner[tile + 1] == NONE:
				ring[(at + STEP + noise[tile + 1] / NOISE_DIVISOR) % _RING].append(((tile + 1) << 8) | area)
				waiting += 1
			if tile >= width and open[tile - width] == 1 and owner[tile - width] == NONE:
				ring[(at + STEP + noise[tile - width] / NOISE_DIVISOR) % _RING].append(((tile - width) << 8) | area)
				waiting += 1
			if tile + width < tiles and open[tile + width] == 1 and owner[tile + width] == NONE:
				ring[(at + STEP + noise[tile + width] / NOISE_DIVISOR) % _RING].append(((tile + width) << 8) | area)
				waiting += 1
		at += 1
	return owner


## Integer square root, at least 1.
static func _root(value: int) -> int:
	var root := 1
	while (root + 1) * (root + 1) <= value:
		root += 1
	return root
