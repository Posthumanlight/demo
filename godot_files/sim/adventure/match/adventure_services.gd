class_name AdventureServices
extends RefCounted
## The stateless services of a match on the adventure map, wired together. Composition roots (the match screen, tests, later
## the server) create them once.

var contacts: Array[ContactRule] = []
var visits: VisitService
var planner: RoutePlanner
var engine: AdventureEngine


static func create_default() -> AdventureServices:
	var out := new()
	out.contacts = ContactRules.create_default()
	out.visits = VisitService.new()
	out.planner = RoutePlanner.new(out.contacts)
	out.engine = AdventureEngine.new() \
			.register(MoveHeroOrder.TYPE, MoveHeroHandler.new(out.contacts, out.visits)) \
			.register(TradeOrder.TYPE, TradeHandler.new()) \
			.register(HireOrder.TYPE, HireHandler.new()) \
			.register(ChooseOrder.TYPE, ChooseHandler.new()) \
			.register(LearnTalentOrder.TYPE, LearnTalentHandler.new()) \
			.add_day_end_step(IncomeStep.new()) \
			.add_day_end_step(RefillMovementStep.new()) \
			.add_day_end_step(NewWeekStep.new())
	return out
