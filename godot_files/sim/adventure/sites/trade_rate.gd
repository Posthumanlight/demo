class_name TradeRate
extends RefCounted
## What a market gives for what (docs/strategic design/resources-and-economy.md §3): the smallest exchange of two resources that
## gives at least one unit, rounded in the market's favour. The rule of the order and the market's window both ask here.

## So much of the one for so much of the other.
var give_lot := 0
var get_lot := 0


## The player gets `percent` of the value it gives. Null if one of the two is unknown or not traded, or if they are the same.
static func of(give: GameResourceDef, want: GameResourceDef, percent: int) -> TradeRate:
	if give == null or want == null or give == want or not give.tradable or not want.tradable:
		return null
	# Both in hundredths of gold: what one unit wanted is worth, and what the market counts one unit given for.
	var needed := want.value * 100
	var counted := give.value * percent
	var out := new()
	if needed >= counted:
		out.give_lot = (needed + counted - 1) / counted
		out.get_lot = 1
	else:
		out.give_lot = 1
		out.get_lot = counted / needed
	return out
