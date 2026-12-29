class_name TradeEffect
extends OpenScreenEffect
## A market: exchanges resources for part of their value (docs/strategic design/resources-and-economy.md §3). Opens its window;
## trading is an order of its own (TradeOrder).

## How much of the value the player gives comes back, before talents.
@export var return_pct := 50


## What comes back for this hero, an AdventureHero (untyped here like VisitEffect.apply's context); never more than everything.
func percent_for(hero: RefCounted) -> int:
	return mini(100, return_pct + (hero as AdventureHero).stat(HeroStatIds.TRADE_PCT))


func describe() -> String:
	return "Trades resources for %d %% of their value" % return_pct


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := super(resource_ids)
	if return_pct < 1 or return_pct > 100:
		errors.append("the market must return 1 to 100 percent")
	return errors
