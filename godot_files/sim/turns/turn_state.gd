class_name TurnState
extends RefCounted
## The only turn bookkeeping of a battle (docs/design/turn-order-and-actions.md): the round, its actor
## order, who is active and what the active actor has used. Changed only by TurnSequencer and BattleEngine.
## Plain ints and arrays, so a snapshot (to_dict) is trivial when the server needs one.

const NO_ACTOR := -1
const Code = OrderResult.Code

## 0 until the battle starts.
var round_number := 0
## Actor ids of the current round, fixed when the round starts (actors that left the battle are skipped,
## not removed).
var order: Array[int] = []
## Index of the active actor in `order` (-1 before the first turn of a round).
var index := -1
var moved := false
## Actions paid this turn, and how many the actor may pay (its actions_per_turn stat, read when the turn starts).
var actions_used := 0
var actions_allowed := 1
var ended := false
## True from round_ended until the next round starts (while the round-end steps and victory check run).
var round_over := false
## Extra turns granted during the current turn; the next one goes after them (FIFO). Reset by begin_turn.
var _extra_this_turn := 0
## Side order of round 1; later rounds rotate it (TurnOrder.side_order_for_round).
var base_side_order := PackedInt32Array()


func _init(p_base_side_order: PackedInt32Array) -> void:
	base_side_order = p_base_side_order.duplicate()


func has_started() -> bool:
	return round_number > 0


func active_id() -> int:
	return order[index] if index >= 0 and index < order.size() else NO_ACTOR


func is_active(actor_id: int) -> bool:
	return actor_id != NO_ACTOR and actor_id == active_id()


func can_move() -> bool:
	return not moved and not ended


func can_act() -> bool:
	return actions_used < actions_allowed and not ended


## Actor ids still to act this round, the active one first.
func remaining() -> Array[int]:
	var out: Array[int] = []
	if index >= 0:
		out.assign(order.slice(index))
	return out


## OK if the active actor can still pay `cost`.
func check_affordable(cost: TurnCost) -> OrderResult:
	if cost.uses_move and not can_move():
		return OrderResult.fail(Code.MOVE_USED, "the actor has already moved this turn")
	if cost.uses_action and not can_act():
		return OrderResult.fail(Code.ACTION_USED, "the actor has already acted this turn")
	return OrderResult.ok()


func pay(cost: TurnCost) -> void:
	moved = moved or cost.uses_move
	if cost.uses_action:
		actions_used += 1
	ended = ended or cost.ends_turn


func start_round(p_round: int, p_order: Array[int]) -> void:
	round_number = p_round
	order = p_order.duplicate()
	index = -1
	round_over = false


## Inserts a full extra turn for `actor_id` right after the current turn, after any extra turns already
## granted this turn (so they run in the order granted). The order bar (remaining()) shows it.
func grant_extra_turn(actor_id: int) -> void:
	order.insert(index + 1 + _extra_this_turn, actor_id)
	_extra_this_turn += 1


## How many extra turns were granted during the current turn and not dropped since (read-only; snapshots).
func extra_turns_granted() -> int:
	return _extra_this_turn


## Removes every turn of `actor_id` still to come this round (after the active one), including extra turns
## granted to it; slots already taken stay. A stack revived from its corpse acts from the next round
## (turn-order-and-actions.md §1.2).
func drop_pending(actor_id: int) -> void:
	for i in range(order.size() - 1, index, -1):
		if order[i] != actor_id:
			continue
		order.remove_at(i)
		if i <= index + _extra_this_turn:  # one of this turn's extra turns: later grants still go after the rest
			_extra_this_turn -= 1


## Makes the actor at `p_index` active with a fresh turn.
func begin_turn(p_index: int, p_actions_allowed := 1) -> void:
	index = p_index
	moved = false
	actions_used = 0
	actions_allowed = p_actions_allowed
	ended = false
	_extra_this_turn = 0
