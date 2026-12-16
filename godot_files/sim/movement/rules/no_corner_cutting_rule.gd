class_name NoCornerCuttingRule
extends MovementRule
## Ground movement: a diagonal step is allowed only if both orthogonal corner
## positions could be passed through (§6.4). "Could be passed through" is
## delegated to the transit rules, so the definition is not duplicated here.
##
## Hot path: searches try all 8 directions from one anchor in a row, and the four diagonals share the four
## orthogonal corners, so the transit result per corner is remembered for the current (context, from) pair.
## A MoveContext belongs to one search or validation over an unchanging state (see MoveContext), so the memo
## is never stale; a new context or anchor starts it afresh.

const _UNKNOWN := -2

var _transit: MovementRuleSet
var _memo_ctx_id := 0
var _memo_from := Vector2i.ZERO
## Transit cost (or BLOCKED) of the corner step from `_memo_from`: E, W, S, N.
var _memo := PackedInt32Array([_UNKNOWN, _UNKNOWN, _UNKNOWN, _UNKNOWN])


func _init(transit: MovementRuleSet) -> void:
	_transit = transit


func step_cost(ctx: MoveContext, from: Vector2i, to: Vector2i, cost: int) -> int:
	var dir := to - from
	if dir.x == 0 or dir.y == 0:  # not diagonal (GridMath.is_diagonal, inlined: hot path)
		return cost
	var ctx_id := ctx.get_instance_id()
	if ctx_id != _memo_ctx_id or from != _memo_from:
		_memo_ctx_id = ctx_id
		_memo_from = from
		_memo.fill(_UNKNOWN)
	# The two corners of Footprint.corner_anchors, without building the array (hot path).
	var slot := 0 if dir.x > 0 else 1
	if _memo[slot] == _UNKNOWN:
		_memo[slot] = _transit.step_cost(ctx, from, from + Vector2i(dir.x, 0), GridMath.ORTHO_COST)
	if _memo[slot] == BLOCKED:
		return BLOCKED
	slot = 2 if dir.y > 0 else 3
	if _memo[slot] == _UNKNOWN:
		_memo[slot] = _transit.step_cost(ctx, from, from + Vector2i(0, dir.y), GridMath.ORTHO_COST)
	if _memo[slot] == BLOCKED:
		return BLOCKED
	return cost
