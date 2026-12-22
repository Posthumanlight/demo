class_name AdventureTravel
extends RefCounted
## The one place that decides which tiles of the adventure map an army can enter and what they cost. Feed the result to
## TileSearch.


## Per tile the cost factor of entering it; TileSearch.BLOCKED on impassable terrain and under solid objects.
## `avoid_guards` also blocks every tile a guard stands on or next to: where an army can go without a fight.
static func enter_costs(map: AdventureMapDef, rules: AdventureRules, avoid_guards := false) -> PackedInt32Array:
	var palette := PackedInt32Array()
	for id in map.terrain_ids:
		var terrain := rules.terrain(id)
		palette.append(TileSearch.BLOCKED if terrain == null else terrain.enter_cost())
	var out := PackedInt32Array()
	out.resize(map.terrain.size())
	for i in map.terrain.size():
		out[i] = palette[map.terrain[i]]
	for item in map.objects:
		var def := rules.object_def(item.def_id)
		if def != null and def.is_solid():
			_block(out, map, Rect2i(item.anchor, def.size))
	if avoid_guards:
		for guard in map.guards:
			_block(out, map, Rect2i(guard.cell, Vector2i.ONE).grow(1))
	return out


static func _block(costs: PackedInt32Array, map: AdventureMapDef, area: Rect2i) -> void:
	var inside := area.intersection(Rect2i(Vector2i.ZERO, map.size))
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			costs[y * map.size.x + x] = TileSearch.BLOCKED
