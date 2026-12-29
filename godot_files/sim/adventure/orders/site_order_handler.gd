class_name SiteOrderHandler
extends AdventureOrderHandler
## The rules all orders given at a place share: an own hero stands at the visit tile of a thing that is still there and offers
## this. Movement plays no part. Subclasses say which offer they need, what else must be true and what happens; they don't
## override validate and apply.


func validate(state: AdventureState, order: AdventureOrder) -> AdventureOrderResult:
	var given := order as SiteOrder
	var check := check_hero(state, given.player, given.hero_id)
	if not check.is_ok():
		return check
	var here := state.index.visited_at(state.hero(given.hero_id).cell)
	if not here.has(given.object_id) or state.is_taken(given.object_id):
		return AdventureOrderResult.fail(OrderResult.Code.NOT_THERE,
				"hero %d is not at object %d" % [given.hero_id, given.object_id])
	var visit := _visit(state, given)
	var offer := visit.def.offer(_offer_type())
	if offer == null:
		return AdventureOrderResult.fail(OrderResult.Code.NOT_THERE,
				"'%s' has nothing for '%s'" % [visit.def.id, given.order_type()])
	return _check(visit, offer, given)


func apply(state: AdventureState, order: AdventureOrder) -> Array[AdventureEvent]:
	var given := order as SiteOrder
	var visit := _visit(state, given)
	_carry_out(visit, visit.def.offer(_offer_type()), given)
	return visit.events


## The class of the visit effect the order uses.
func _offer_type() -> Script:
	push_error("%s must override _offer_type()" % get_script().resource_path)
	assert(false)
	return null


## What else must be true. Never changes the state.
func _check(_visit_there: VisitContext, _offer: VisitEffect, _order: SiteOrder) -> AdventureOrderResult:
	push_error("%s must override _check()" % get_script().resource_path)
	assert(false)
	return null


## Does it, through the visit, which notes the events.
func _carry_out(_visit_there: VisitContext, _offer: VisitEffect, _order: SiteOrder) -> void:
	push_error("%s must override _carry_out()" % get_script().resource_path)
	assert(false)


static func _visit(state: AdventureState, order: SiteOrder) -> VisitContext:
	return VisitContext.new(state, state.hero(order.hero_id), order.object_id, true)
