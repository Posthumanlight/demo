class_name TurnOrder
extends RefCounted
## Builds a round's actor order (docs/design/turn-order-and-actions.md §1.1):
##   1. speed, highest first (read once, when the round starts);
##   2. ties: by side, in the round's side order (the base order rotated by one side per round);
##   3. within a side: its commander first, then by actor id.
## All keys are integers, so the order is deterministic.


## The base side order rotated for round `round_number` (round 1 = base order; each round moves the first
## side to the end).
static func side_order_for_round(base: PackedInt32Array, round_number: int) -> PackedInt32Array:
	var n := base.size()
	var out := PackedInt32Array()
	if n == 0:
		return out
	var shift := (round_number - 1) % n
	for i in n:
		out.append(base[(i + shift) % n])
	return out


## Actor ids in turn order.
static func build(entries: Array[TurnEntry], side_order: PackedInt32Array) -> Array[int]:
	var position: Dictionary[int, int] = {}
	for i in side_order.size():
		position[side_order[i]] = i
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a: TurnEntry, b: TurnEntry) -> bool:
		if a.speed != b.speed:
			return a.speed > b.speed
		var side_a: int = position.get(a.side, side_order.size())
		var side_b: int = position.get(b.side, side_order.size())
		if side_a != side_b:
			return side_a < side_b
		if a.is_commander != b.is_commander:
			return a.is_commander
		return a.actor_id < b.actor_id)
	var ids: Array[int] = []
	for entry: TurnEntry in sorted:
		ids.append(entry.actor_id)
	return ids


## Entries for every actor in the battle (living units, and commanders whose side is still in it), with its
## current effective speed.
static func entries_for(state: BattleState) -> Array[TurnEntry]:
	var out: Array[TurnEntry] = []
	for actor in state.sorted_actors():
		out.append(TurnEntry.new(actor.id, actor.side, actor.speed(), actor.is_commander()))
	return out
