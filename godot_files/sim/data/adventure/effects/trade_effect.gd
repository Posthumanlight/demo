class_name TradeEffect
extends OpenScreenEffect
## A market: exchanges resources for part of their value (docs/strategic design/resources-and-economy.md §3). Opens its window;
## trading is an order of its own (TradeOrder).

## How much of what the player gives comes back.
@export var return_pct := 50


func describe() -> String:
	return "Trades resources for %d %% of their value" % return_pct


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := super(resource_ids)
	if return_pct < 1 or return_pct > 100:
		errors.append("the market must return 1 to 100 percent")
	return errors
