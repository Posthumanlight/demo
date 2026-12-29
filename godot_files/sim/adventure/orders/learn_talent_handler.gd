class_name LearnTalentHandler
extends AdventureOrderHandler
## Learning a talent (docs/strategic design/hero-talents.md §3): one of those on offer now, wherever the hero is.


func validate(state: AdventureState, order: AdventureOrder) -> AdventureOrderResult:
	var learn := order as LearnTalentOrder
	var check := check_hero(state, learn.player, learn.hero_id)
	if not check.is_ok():
		return check
	for talent in TalentOffers.of(state, state.hero(learn.hero_id)):
		if talent.id == learn.talent_id:
			return AdventureOrderResult.ok()
	return AdventureOrderResult.fail(OrderResult.Code.NOT_ON_OFFER,
			"hero %d is not offered '%s'" % [learn.hero_id, learn.talent_id])


func apply(state: AdventureState, order: AdventureOrder) -> Array[AdventureEvent]:
	var learn := order as LearnTalentOrder
	state.hero(learn.hero_id).learn(learn.talent_id)
	return [TalentLearnedEvent.new(learn.player, learn.hero_id, learn.talent_id)]
