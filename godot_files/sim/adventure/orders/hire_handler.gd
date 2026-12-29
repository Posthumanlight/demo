class_name HireHandler
extends SiteOrderHandler
## Hiring at a mercenary camp (docs/strategic design/armies.md §2).

const Code := OrderResult.Code


func _offer_type() -> Script:
	return HireEffect


func _check(visit: VisitContext, _offer: VisitEffect, order: SiteOrder) -> AdventureOrderResult:
	var hire := order as HireOrder
	var left := HireOffers.left(visit.state, hire.object_id, hire.unit_id)
	if hire.count < 1 or hire.count > left:
		return AdventureOrderResult.fail(Code.NOT_ON_OFFER, "%d of '%s', %d are left" % [hire.count, hire.unit_id, left])
	if not visit.hero.army.has_room(hire.unit_id, hire.count):
		return AdventureOrderResult.fail(Code.ARMY_FULL, "no place for '%s'" % hire.unit_id)
	if not visit.state.player(hire.player).can_pay(_cost(visit, hire)):
		return AdventureOrderResult.fail(Code.NOT_ENOUGH_RESOURCE, "too little gold for %d of '%s'" % [hire.count, hire.unit_id])
	return AdventureOrderResult.ok()


func _carry_out(visit: VisitContext, _offer: VisitEffect, order: SiteOrder) -> void:
	var hire := order as HireOrder
	visit.pay(_cost(visit, hire))
	visit.hero.army.add(hire.unit_id, hire.count)
	visit.state.note_hired(hire.object_id, hire.unit_id, hire.count)
	visit.events.append(UnitsHiredEvent.new(hire.player, hire.hero_id, hire.object_id, hire.unit_id, hire.count))


static func _cost(visit: VisitContext, hire: HireOrder) -> Dictionary[StringName, int]:
	return {AdventureRules.GOLD: HireOffers.price(visit.state.rules, visit.hero, hire.unit_id) * hire.count}
