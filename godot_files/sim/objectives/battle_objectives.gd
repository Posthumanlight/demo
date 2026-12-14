class_name BattleObjectives
extends RefCounted
## The runtime objective state of one battle (BattleState.objectives): site owners, each side's primary and
## hand of secondaries, and VP (docs/design/objectives-and-victory.md §3). Plain serializable data.
## The mutators (set_owner, add_to_hand, remove_from_hand, next_mission_id, add_vp) are for ObjectiveService
## only; everything else may read.

const VERSION := 1

## The scenario's objective data; null when the scenario has no objective play.
var setup: ObjectiveSetup
var _sites: Dictionary[StringName, SiteState] = {}
var _primaries: Dictionary[int, Mission] = {}
var _hands: Dictionary[int, Array] = {}
var _vp: Dictionary[int, int] = {}
var _next_mission_id := 1


## Builds the starting state: sites unowned, one primary per assignment (ids ascending by side), empty hands, 0 VP.
static func from_setup(p_setup: ObjectiveSetup, sides: PackedInt32Array) -> BattleObjectives:
	var out := new()
	out.setup = p_setup
	if p_setup == null:
		return out
	for s in p_setup.sites:
		var st := SiteState.new()
		st.id = s.id
		st.display_name = s.display_name
		st.cell = s.cell
		out._sites[s.id] = st
	var sorted_sides := sides.duplicate()
	sorted_sides.sort()
	for side in sorted_sides:
		out._vp[side] = 0
		for a in p_setup.primaries:
			if a.side == side:
				var m := Mission.new()
				m.id = out._next_mission_id
				out._next_mission_id += 1
				m.def_id = a.objective.id
				m.side = side
				out._primaries[side] = m
	return out


func has_vp_play() -> bool:
	return setup != null


func hand_size() -> int:
	return setup.hand_size if setup != null else 0


func vp_cap() -> int:
	return setup.vp_cap if setup != null else 0


func round_limit() -> int:
	return setup.round_limit if setup != null else 0


func site(id: StringName) -> SiteState:
	return _sites.get(id)


func sorted_sites() -> Array[SiteState]:
	var out: Array[SiteState] = []
	var ids: Array[String] = []
	for id in _sites:
		ids.append(String(id))
	ids.sort()
	for id in ids:
		out.append(_sites[StringName(id)])
	return out


func site_at(cell: Vector2i) -> SiteState:
	for s in sorted_sites():
		if s.cell == cell:
			return s
	return null


func owner_side(site_id: StringName) -> int:
	var s: SiteState = _sites.get(site_id)
	return s.owner_side if s != null else 0


## ObjectiveService only.
func set_owner(site_id: StringName, side: int) -> void:
	var s: SiteState = _sites.get(site_id)
	if s != null:
		s.owner_side = side


func primary(side: int) -> Mission:
	return _primaries.get(side)


## Every side's primary, by ascending side.
func sorted_primaries() -> Array[Mission]:
	var out: Array[Mission] = []
	for side: int in _sorted_keys(_primaries):
		out.append(_primaries[side])
	return out


## A copy of the side's hand, in mission-id order.
func hand(side: int) -> Array[Mission]:
	var out: Array[Mission] = []
	for m: Mission in _hands.get(side, []):
		out.append(m)
	return out


## ObjectiveService only.
func add_to_hand(mission: Mission) -> void:
	var list: Array = _hands.get(mission.side, [])
	list.append(mission)
	list.sort_custom(func(a: Mission, b: Mission) -> bool: return a.id < b.id)
	_hands[mission.side] = list


## ObjectiveService only. False if the side's hand has no such mission.
func remove_from_hand(side: int, mission_id: int) -> bool:
	var list: Array = _hands.get(side, [])
	for i in list.size():
		if (list[i] as Mission).id == mission_id:
			list.remove_at(i)
			return true
	return false


## ObjectiveService only. Returns the next mission id and advances it.
func next_mission_id() -> int:
	var id := _next_mission_id
	_next_mission_id += 1
	return id


## The objective definition with this id, from the setup's primaries and secondary pool; null if unknown.
func def(def_id: StringName) -> ObjectiveDef:
	if setup == null:
		return null
	for a in setup.primaries:
		if a.objective.id == def_id:
			return a.objective
	for d in setup.secondary_pool:
		if d.id == def_id:
			return d
	return null


func side_vp(side: int) -> int:
	return _vp.get(side, 0)


## ObjectiveService only.
func add_vp(side: int, amount: int) -> void:
	_vp[side] = side_vp(side) + amount


func alliance_vp(relations: SideRelations, side: int) -> int:
	var total := 0
	for s in relations.alliance_sides(side):
		total += side_vp(s)
	return total


## One {"sides": PackedInt32Array, "vp": int} per alliance, in relations.alliances() order.
func alliance_totals(relations: SideRelations) -> Array:
	var out := []
	for group in relations.alliances():
		out.append({"sides": group, "vp": alliance_vp(relations, group[0])})
	return out


## The VP endings' shared comparison (objectives-and-victory.md §1): the alliance_totals entries with the
## highest total among the alliances that still have a side in `sides_in_battle` (an alliance out of the battle
## can't win on VP) and at least `min_vp` VP. One entry is the unique leader. Empty (nobody qualifies) or two or
## more (a tie for the top) means no single leader: the VP cap plays on, the round limit is a draw.
func top_alliances(relations: SideRelations, sides_in_battle: PackedInt32Array, min_vp: int = 0) -> Array:
	var best := -1
	var top := []
	for entry: Dictionary in alliance_totals(relations):
		var vp: int = entry["vp"]
		if vp < min_vp or not _any_in(entry["sides"], sides_in_battle):
			continue
		if vp > best:
			best = vp
			top = [entry]
		elif vp == best:
			top.append(entry)
	return top


static func _any_in(sides: PackedInt32Array, among: PackedInt32Array) -> bool:
	for side in sides:
		if among.has(side):
			return true
	return false


func to_dict() -> Dictionary:
	var sites := []
	for s in sorted_sites():
		sites.append({"id": String(s.id), "owner": s.owner_side})
	var vp := []
	for side in _sorted_keys(_vp):
		vp.append([side, _vp[side]])
	var primaries := []
	for side in _sorted_keys(_primaries):
		primaries.append(_primaries[side].to_dict())
	var hands := []
	for side in _sorted_keys(_hands):
		var missions := []
		for m: Mission in _hands[side]:
			missions.append(m.to_dict())
		hands.append({"side": side, "missions": missions})
	return {"v": VERSION, "sites": sites, "vp": vp, "primaries": primaries, "hands": hands,
		"next_mission_id": _next_mission_id}


## Restores owners, VP, primaries, hands and the next mission id on top of the setup's sites.
static func from_dict(d: Dictionary, p_setup: ObjectiveSetup) -> SimResult:
	if int(d.get("v", -1)) != VERSION:
		return SimResult.fail(PackedStringArray(["objective state has version %s, expected %d" % [d.get("v"), VERSION]]))
	var out := from_setup(p_setup, PackedInt32Array())
	var seen_sites: Dictionary[StringName, bool] = {}
	for item: Dictionary in d.get("sites", []):
		var site_id := StringName(String(item["id"]))
		if not out._sites.has(site_id):
			return SimResult.fail(PackedStringArray(["saved objective state has site '%s', which the setup does not" % site_id]))
		seen_sites[site_id] = true
		out.set_owner(site_id, int(item["owner"]))
	for site_id in out._sites:
		if not seen_sites.has(site_id):
			return SimResult.fail(PackedStringArray(["saved objective state is missing site '%s'" % site_id]))
	for pair: Array in d.get("vp", []):
		out._vp[int(pair[0])] = int(pair[1])
	out._primaries.clear()
	for item: Dictionary in d.get("primaries", []):
		var m := Mission.from_dict(item)
		if out.def(m.def_id) == null:
			return SimResult.fail(PackedStringArray(["saved primary %d has unknown objective '%s'" % [m.id, m.def_id]]))
		out._primaries[m.side] = m
	for entry: Dictionary in d.get("hands", []):
		for item: Dictionary in entry.get("missions", []):
			var m := Mission.from_dict(item)
			if m.side != int(entry.get("side", -1)):
				return SimResult.fail(PackedStringArray(["saved mission %d is in side %s's hand but belongs to side %d" % [m.id, entry.get("side"), m.side]]))
			if out.def(m.def_id) == null:
				return SimResult.fail(PackedStringArray(["saved mission %d has unknown objective '%s'" % [m.id, m.def_id]]))
			out.add_to_hand(m)
	out._next_mission_id = int(d.get("next_mission_id", 1))
	return SimResult.ok(out)


func _sorted_keys(dict: Dictionary) -> Array:
	var keys := dict.keys()
	keys.sort()
	return keys
