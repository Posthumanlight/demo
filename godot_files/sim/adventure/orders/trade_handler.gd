class_name TradeHandler
extends SiteOrderHandler
## Trading at a market (docs/strategic design/resources-and-economy.md §3).

const Code := OrderResult.Code


func _offer_type() -> Script:
	return TradeEffect


func _check(visit: VisitContext, offer: VisitEffect, order: SiteOrder) -> AdventureOrderResult:
	var trade := order as TradeOrder
	var rate := _rate(visit, offer, trade)
	if rate == null:
		return AdventureOrderResult.fail(Code.NOT_ON_OFFER, "no trade of '%s' for '%s'" % [trade.give, trade.want])
	if trade.lots < 1 or trade.lots > TradeOrder.MAX_LOTS:
		return AdventureOrderResult.fail(Code.NOT_ON_OFFER, "%d lots" % trade.lots)
	if not visit.state.player(trade.player).can_pay(_price(rate, trade)):
		return AdventureOrderResult.fail(Code.NOT_ENOUGH_RESOURCE, "too little '%s' for %d lots" % [trade.give, trade.lots])
	return AdventureOrderResult.ok()


func _carry_out(visit: VisitContext, offer: VisitEffect, order: SiteOrder) -> void:
	var trade := order as TradeOrder
	var rate := _rate(visit, offer, trade)
	visit.pay(_price(rate, trade))
	visit.gain(trade.want, rate.get_lot * trade.lots)


static func _rate(visit: VisitContext, offer: VisitEffect, trade: TradeOrder) -> TradeRate:
	var rules := visit.state.rules
	return TradeRate.of(rules.resource(trade.give), rules.resource(trade.want), (offer as TradeEffect).percent_for(visit.hero))


static func _price(rate: TradeRate, trade: TradeOrder) -> Dictionary[StringName, int]:
	return {trade.give: rate.give_lot * trade.lots}
