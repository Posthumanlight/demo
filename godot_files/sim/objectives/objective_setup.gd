class_name ObjectiveSetup
extends Resource
## A scenario's objective play: sites, each side's primary and the shared secondary pool
## (docs/design/objectives-and-victory.md §3). Null on the scenario = no objective play.

const MAX_HAND_SIZE := 5

@export var sites: Array[ObjectiveSite] = []
@export var primaries: Array[PrimaryAssignment] = []
@export var secondary_pool: Array[ObjectiveDef] = []
@export var hand_size: int = 2
## First alliance to reach this many VP wins (0 = off).
@export var vp_cap: int = 0
## Last round to play; the most VP then wins (0 = off).
@export var round_limit: int = 0


static func create(p_sites: Array[ObjectiveSite], p_primaries: Array[PrimaryAssignment],
		p_secondary_pool: Array[ObjectiveDef], p_hand_size: int = 2, p_vp_cap: int = 0,
		p_round_limit: int = 0) -> ObjectiveSetup:
	var s := ObjectiveSetup.new()
	s.sites = p_sites.duplicate()
	s.primaries = p_primaries.duplicate()
	s.secondary_pool = p_secondary_pool.duplicate()
	s.hand_size = p_hand_size
	s.vp_cap = p_vp_cap
	s.round_limit = p_round_limit
	return s


func validate(map: BattleMapDef, tags: TagRegistry, sides: PackedInt32Array) -> PackedStringArray:
	var errors := PackedStringArray()
	_validate_sites(map, errors)
	var defs: Array[ObjectiveDef] = []
	var primary_sides: Dictionary[int, bool] = {}
	for i in primaries.size():
		var a := primaries[i]
		if a == null:
			errors.append("primary %d is null" % i)
			continue
		if not sides.has(a.side):
			errors.append("primary %d is for side %d, which is not in the battle" % [i, a.side])
		if primary_sides.has(a.side):
			errors.append("side %d has more than one primary" % a.side)
		primary_sides[a.side] = true
		if a.objective == null:
			errors.append("primary %d has no objective" % i)
			continue
		if a.objective.category != ObjectiveDef.Category.PRIMARY:
			errors.append("primary %d ('%s') is not a primary objective" % [i, a.objective.id])
		defs.append(a.objective)
	for i in secondary_pool.size():
		var d := secondary_pool[i]
		if d == null:
			errors.append("secondary pool entry %d is null" % i)
			continue
		if d.category != ObjectiveDef.Category.SECONDARY:
			errors.append("secondary pool entry %d ('%s') is not a secondary objective" % [i, d.id])
		defs.append(d)
	_validate_defs(defs, tags, errors)
	if hand_size < 0 or hand_size > MAX_HAND_SIZE:
		errors.append("hand_size %d must be in 0..%d" % [hand_size, MAX_HAND_SIZE])
	if vp_cap < 0:
		errors.append("vp_cap %d must not be negative" % vp_cap)
	if round_limit < 0:
		errors.append("round_limit %d must not be negative" % round_limit)
	return errors


func _validate_sites(map: BattleMapDef, errors: PackedStringArray) -> void:
	var ids: Dictionary[StringName, bool] = {}
	var cells: Dictionary[Vector2i, bool] = {}
	for i in sites.size():
		var site := sites[i]
		if site == null:
			errors.append("site %d is null" % i)
			continue
		if site.id == &"":
			errors.append("site %d has an empty id" % i)
		elif ids.has(site.id):
			errors.append("duplicate site id '%s'" % site.id)
		ids[site.id] = true
		if cells.has(site.cell):
			errors.append("site '%s' shares cell %s with another site" % [site.id, site.cell])
		cells[site.cell] = true
		if site.cell.x < 0 or site.cell.y < 0 or site.cell.x >= map.width or site.cell.y >= map.height:
			errors.append("site '%s' at %s is out of bounds" % [site.id, site.cell])
		elif not map.terrain_at(site.cell).passable:
			errors.append("site '%s' at %s is on impassable terrain" % [site.id, site.cell])


## Each def's own errors (once per Resource), and one id may not belong to two different Resources.
func _validate_defs(defs: Array[ObjectiveDef], tags: TagRegistry, errors: PackedStringArray) -> void:
	var by_id: Dictionary[StringName, ObjectiveDef] = {}
	for d in defs:
		if by_id.has(d.id):
			if by_id[d.id] != d:
				errors.append("objective id '%s' is used by two different definitions" % d.id)
			continue
		by_id[d.id] = d
		errors.append_array(d.validate(tags))
