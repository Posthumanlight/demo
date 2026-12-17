class_name MapGenRequest
extends RefCounted
## What to generate (procedural-battle-maps.md §8): preset, biome, the two alliances and their army footprint.

var preset: MapGenPreset
var biome: MapGenBiome
## Exactly 2 in M9, each sorted.
var alliances: Array[PackedInt32Array] = []
## Largest unit footprint edge, 1..3.
var max_footprint := 1
## Per alliance, same order: sum of footprint squares of its stacks.
var deploy_area: Array[int] = []
var size_class := MapSizeClass.SMALL
var seed := 0


## `footprints_by_side` lists each side's stack footprint edges. The size class comes from the largest alliance's
## deploy area (`MapSizeClass.AUTO`) unless `p_size_class` forces one (e.g. the sandbox's size picker); either way it
## is clamped to the preset's allowed classes.
static func for_armies(p_preset: MapGenPreset, p_biome: MapGenBiome, p_alliances: Array[PackedInt32Array],
		footprints_by_side: Dictionary[int, PackedInt32Array], p_seed: int,
		p_size_class: int = MapSizeClass.AUTO) -> MapGenRequest:
	var r := MapGenRequest.new()
	r.preset = p_preset
	r.biome = p_biome
	for alliance in p_alliances:
		var sorted := alliance.duplicate()
		sorted.sort()
		r.alliances.append(sorted)
	r.seed = p_seed
	var biggest := 1
	var largest_area := 0
	for alliance in p_alliances:
		var area := 0
		for side in alliance:
			for edge in footprints_by_side.get(side, PackedInt32Array()):
				area += edge * edge
				biggest = maxi(biggest, edge)
		r.deploy_area.append(area)
		largest_area = maxi(largest_area, area)
	r.max_footprint = biggest
	var wanted := MapSizeClass.for_area(largest_area) if p_size_class == MapSizeClass.AUTO else p_size_class
	var allowed: Array[int] = p_preset.size_classes if p_preset != null else ([] as Array[int])
	r.size_class = MapSizeClass.nearest_allowed(wanted, allowed)
	return r


## The request the preview tool and the golden / sweep tests share: alliances [1] and [2], each one stack of
## `p_max_footprint` (deploy area `p_max_footprint²`), built by `for_armies`; the size class is then forced.
static func simple(p_preset: MapGenPreset, p_biome: MapGenBiome, p_size_class: int, p_max_footprint: int,
		p_seed: int) -> MapGenRequest:
	var alliances: Array[PackedInt32Array] = [PackedInt32Array([1]), PackedInt32Array([2])]
	var footprints: Dictionary[int, PackedInt32Array] = {1: PackedInt32Array([p_max_footprint]),
			2: PackedInt32Array([p_max_footprint])}
	var r := for_armies(p_preset, p_biome, alliances, footprints, p_seed)
	r.size_class = p_size_class
	return r


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if preset == null:
		errors.append("request has no preset")
	else:
		errors.append_array(preset.validate())
	if biome == null:
		errors.append("request has no biome")
	else:
		errors.append_array(biome.validate())
	if alliances.size() != 2:
		errors.append("request needs exactly 2 alliances (got %d)" % alliances.size())
	var seen := {}
	for i in alliances.size():
		if alliances[i].is_empty():
			errors.append("alliance %d is empty" % i)
		for j in range(1, alliances[i].size()):
			if alliances[i][j - 1] > alliances[i][j]:
				errors.append("alliance %d is not sorted" % i)
				break
		for side in alliances[i]:
			if seen.has(side):
				errors.append("side %d is in more than one alliance" % side)
			seen[side] = true
	if max_footprint < 1 or max_footprint > 3:
		errors.append("max_footprint must be 1..3 (got %d)" % max_footprint)
	if deploy_area.size() != 2:
		errors.append("deploy_area needs exactly 2 entries (got %d)" % deploy_area.size())
	for i in deploy_area.size():
		if deploy_area[i] < 1:
			errors.append("deploy_area[%d] must be at least 1 (got %d)" % [i, deploy_area[i]])
	if not MapSizeClass.is_valid(size_class):
		errors.append("size_class %d is not a size class" % size_class)
	return errors
