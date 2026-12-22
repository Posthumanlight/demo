class_name WorldTemplate
extends RefCounted
## What a random map should be like: its regions, how they connect and who starts where (strategic-map-generation.md §3).
## Read from JSON by WorldTemplateParser; `validate` checks the rules that go beyond single fields.

const MIN_PLAYERS := 2

var id: StringName
var name: String
var description: String
var regions: Array[RegionSpec] = []
var connections: Array[ConnectionSpec] = []


func player_count() -> int:
	return start_regions().size()


## In file order.
func start_regions() -> Array[RegionSpec]:
	return regions.filter(func(region: RegionSpec) -> bool: return region.is_start())


## Every broken rule; empty = maps can be generated from it.
func validate(rules: AdventureRules) -> PackedStringArray:
	var errors := PackedStringArray()
	errors.append_array(_start_errors())
	errors.append_array(_region_errors(rules))
	errors.append_array(_match_errors(rules))
	errors.append_array(_connection_errors())
	errors.append_array(_size_errors(rules.tuning))
	return errors


func _start_errors() -> PackedStringArray:
	if player_count() < MIN_PLAYERS:
		return PackedStringArray([
			"a template needs at least %d start regions, found %d" % [MIN_PLAYERS, player_count()]])
	var slots := PackedInt32Array()
	for region in start_regions():
		slots.append(region.start)
	return AdventureRegion.start_slot_errors(slots)


func _region_errors(rules: AdventureRules) -> PackedStringArray:
	var errors := PackedStringArray()
	for region in regions:
		if region.cities + region.nodes.x < 1:
			errors.append("region '%s' needs at least one city or node" % region.id)
		if rules.theme(region.theme) == null:
			errors.append("region '%s': unknown theme '%s'" % [region.id, region.theme])
		if rules.content(region.content) == null:
			errors.append("region '%s': unknown content profile '%s'" % [region.id, region.content])
	return errors


## Every player starts with the same kind of region.
func _match_errors(rules: AdventureRules) -> PackedStringArray:
	var errors := PackedStringArray()
	var starts := start_regions()
	for i in range(1, starts.size()):
		var first := starts[0]
		var other := starts[i]
		var differences := PackedStringArray()
		for field: String in ["cities", "nodes", "content", "guard"]:
			if first.get(field) != other.get(field):
				differences.append(field)
		if _base_cost(first, rules) != _base_cost(other, rules):
			differences.append("travel cost of the theme")
		if not differences.is_empty():
			errors.append("start regions '%s' and '%s' differ in %s" % [first.id, other.id, ", ".join(differences)])
	return errors


## 0 for an unknown theme, which is reported elsewhere.
static func _base_cost(region: RegionSpec, rules: AdventureRules) -> int:
	var theme := rules.theme(region.theme)
	return 0 if theme == null else rules.terrain(theme.base).enter_cost()


func _connection_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary[Vector2i, bool] = {}
	for link in connections:
		var pair := Vector2i(mini(link.from, link.to), maxi(link.from, link.to))
		if link.from == link.to:
			errors.append("region '%s' is connected to itself" % regions[link.from].id)
		elif seen.has(pair):
			errors.append("regions '%s' and '%s' are connected twice" % [regions[pair.x].id, regions[pair.y].id])
		seen[pair] = true
	var reached: Dictionary[int, bool] = {0: true}
	for round_index in regions.size():
		for pair in seen:
			if reached.has(pair.x) or reached.has(pair.y):
				reached[pair.x] = true
				reached[pair.y] = true
	for i in regions.size():
		if not reached.has(i):
			errors.append("region '%s' can't be reached from '%s'" % [regions[i].id, regions[0].id])
	return errors


## With every node range at its maximum.
func _size_errors(tuning: WorldGenTuning) -> PackedStringArray:
	var errors := PackedStringArray()
	var territories := 0
	var land := 0
	for region in regions:
		territories += region.cities + region.nodes.y
		land += region.land(region.nodes.y, tuning)
	if territories > AdventureMapDef.MAX_TERRITORIES:
		errors.append("the map could have %d territories, at most %d are allowed"
				% [territories, AdventureMapDef.MAX_TERRITORIES])
	var side := tuning.map_side(land)
	if side > tuning.max_size:
		errors.append("the map could be %d tiles wide, at most %d are allowed" % [side, tuning.max_size])
	return errors
