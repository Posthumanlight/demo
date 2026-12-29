class_name ChooseHandler
extends SiteOrderHandler
## Taking one of several rewards (docs/strategic design/items-and-map-sites.md §4): it works like any visit effect, then the object
## is gone.


func _offer_type() -> Script:
	return ChoiceEffect


func _check(_visit_there: VisitContext, offer: VisitEffect, order: SiteOrder) -> AdventureOrderResult:
	var option := (order as ChooseOrder).option
	if option < 0 or option >= (offer as ChoiceEffect).options.size():
		return AdventureOrderResult.fail(OrderResult.Code.NOT_ON_OFFER, "no option %d" % option)
	return AdventureOrderResult.ok()


func _carry_out(visit: VisitContext, offer: VisitEffect, order: SiteOrder) -> void:
	(offer as ChoiceEffect).options[(order as ChooseOrder).option].apply(visit)
	visit.use_up()
