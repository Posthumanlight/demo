class_name SiteFixtures
extends RefCounted
## Adventure rules in which everything that places offer has made-up numbers, so that balancing the shipped ones breaks no test
## (test-only). The numbers are those of the examples in docs/strategic design/resources-and-economy.md.

## Resource id -> [base value, traded at the market].
const RESOURCES := {
	&"gold": [1, true], &"metals": [100, true], &"materials": [100, true], &"food": [25, true], &"manpower": [50, false],
}
const STOCK: Dictionary[StringName, int] = {&"gold": 2000, &"metals": 10, &"materials": 10, &"food": 50, &"manpower": 50}
const RETURN_PCT := 50
## At the door of the market of MatchFixtures.
const MARKET_DOOR := Vector2i(3, 8)
## The camp that `map_with_camp` adds to MatchFixtures' map, in the territory of player 1's start.
const CAMP := 12
const CAMP_DOOR := Vector2i(5, 7)


static func rules(powers: Dictionary = ArmyFixtures.POWERS) -> AdventureRules:
	var made := AdventureRules.create(content(powers))
	assert(made.is_ok(), str(made.errors))
	return made.value


## `powers`: the unit types there are, as in ArmyFixtures. The talents are those of TalentFixtures.
static func content(powers: Dictionary = ArmyFixtures.POWERS) -> AdventureContent:
	var out := ArmyFixtures.content(powers)
	var order := 0
	out.resources.clear()
	for id: StringName in RESOURCES:
		order += 1
		out.resources.append(resource(id, RESOURCES[id][0], RESOURCES[id][1], order))
	var start := MatchStartDef.new()
	start.resources = STOCK.duplicate()
	start.heroes = out.match_start.heroes
	out.match_start = start
	offer(out, &"market", [trade(RETURN_PCT)])
	offer(out, &"mercenary_camp", [hire(2, 150)])
	offer(out, &"treasure_chest", [choice([gold(1000), experience(500)])])
	TalentFixtures.apply(out)
	return out


static func resource(id: StringName, value: int, tradable := true, order := 0) -> GameResourceDef:
	var out := GameResourceDef.new()
	out.id = id
	out.display_name = String(id).capitalize()
	out.value = value
	out.tradable = tradable
	out.order = order
	return out


static func trade(return_pct: int) -> TradeEffect:
	var out := TradeEffect.new()
	out.screen = &"market"
	out.return_pct = return_pct
	return out


static func hire(types: int, worth: int) -> HireEffect:
	var out := HireEffect.new()
	out.screen = &"mercenary_camp"
	out.types = types
	out.worth = worth
	return out


static func choice(options: Array[VisitEffect]) -> ChoiceEffect:
	var out := ChoiceEffect.new()
	out.screen = &"chest"
	out.options = options
	return out


static func gold(amount: int) -> GrantResourceEffect:
	var out := GrantResourceEffect.new()
	out.resource = &"gold"
	out.amount = amount
	return out


static func experience(amount: int) -> GrantExperienceEffect:
	var out := GrantExperienceEffect.new()
	out.amount = amount
	return out


static func map_with_camp(with_rules: AdventureRules) -> AdventureMapDef:
	return MatchFixtures.three_homes_builder(with_rules).object(&"mercenary_camp", CAMP_DOOR + Vector2i.UP).build()


static func state_with_camp(with_rules: AdventureRules) -> AdventureState:
	return MatchFixtures.state_on(map_with_camp(with_rules), with_rules)


## Gives a map object other visit effects than the shipped ones.
static func offer(content_to_change: AdventureContent, object_id: StringName, effects: Array[VisitEffect]) -> void:
	for i in content_to_change.objects.size():
		if content_to_change.objects[i].id == object_id:
			var changed: MapObjectDef = content_to_change.objects[i].duplicate()
			changed.on_visit = effects
			content_to_change.objects[i] = changed
