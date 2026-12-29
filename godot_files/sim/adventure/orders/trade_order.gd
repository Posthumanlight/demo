class_name TradeOrder
extends SiteOrder
## Exchange one resource for another at the market a hero stands at (docs/strategic design/resources-and-economy.md §3).

const TYPE := &"trade"
## Far more than anybody can pay for; keeps the sums far from the limits of an integer.
const MAX_LOTS := 1_000_000

## Resource ids.
var give: StringName
var want: StringName
## How many lots (TradeRate).
var lots: int


func _init(p_player: int, p_hero_id: int, p_object_id: int, p_give: StringName, p_want: StringName, p_lots: int) -> void:
	super(p_player, p_hero_id, p_object_id)
	give = p_give
	want = p_want
	lots = p_lots


static func from_dict(d: Dictionary) -> TradeOrder:
	return new(int(d["player"]), int(d["hero"]), int(d["object"]), StringName(str(d["give"])), StringName(str(d["want"])),
			int(d["lots"]))


func order_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return super().merged({"give": String(give), "want": String(want), "lots": lots})
