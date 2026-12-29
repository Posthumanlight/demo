class_name TalentFixtures
extends RefCounted
## Levels and talents made up for tests: nothing here changes when the shipped ones are balanced (test-only).
##
##   ride_1 -> ride_2 -> ride_3   +10 % movement each        ride_1 -> gallop   +6 movement
##   haggle_1 -> haggle_2         market +10 points each
##   lead_1                       hiring -10 %
##   study_1                      +10 % experience
##   rest_1                       +5 movement

const THRESHOLDS: Array[int] = [1000, 2000, 3200, 4000, 5000, 6000, 7000, 8000, 9000, 10000]


## Puts them into the content instead of the shipped ones.
static func apply(content: AdventureContent) -> void:
	content.hero_growth = growth(THRESHOLDS)
	content.talents = talents()


static func growth(thresholds: Array[int]) -> HeroGrowthDef:
	var out := HeroGrowthDef.new()
	out.thresholds = PackedInt32Array(thresholds)
	return out


static func talents() -> Array[TalentDef]:
	return [
		talent(&"ride_1", [], HeroStatIds.MOVEMENT, 10, StatModifier.Kind.PERCENT),
		talent(&"ride_2", [&"ride_1"], HeroStatIds.MOVEMENT, 10, StatModifier.Kind.PERCENT),
		talent(&"ride_3", [&"ride_2"], HeroStatIds.MOVEMENT, 10, StatModifier.Kind.PERCENT),
		talent(&"gallop", [&"ride_1"], HeroStatIds.MOVEMENT, 6),
		talent(&"haggle_1", [], HeroStatIds.TRADE_PCT, 10),
		talent(&"haggle_2", [&"haggle_1"], HeroStatIds.TRADE_PCT, 10),
		talent(&"lead_1", [], HeroStatIds.HIRE_DISCOUNT_PCT, 10),
		talent(&"study_1", [], HeroStatIds.EXPERIENCE_PCT, 10),
		talent(&"rest_1", [], HeroStatIds.MOVEMENT, 5),
	]


static func talent(id: StringName, requires: Array[StringName], stat: StringName, value: int,
		kind := StatModifier.Kind.ADD) -> TalentDef:
	var out := TalentDef.new()
	out.id = id
	out.display_name = String(id).capitalize()
	out.requires = requires
	out.modifiers = [StatModifierDef.create(stat, kind, value)]
	return out


## Gives a hero these talents and the experience for exactly `open` further choices.
static func teach(hero: AdventureHero, known: Array[StringName], open := 0) -> void:
	for id in known:
		hero.learn(id)
	var choices := known.size() + open
	hero.experience = THRESHOLDS[choices - 1] if choices > 0 else 0
