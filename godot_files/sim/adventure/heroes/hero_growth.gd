class_name HeroGrowth
extends RefCounted
## The only code that gives heroes experience (docs/strategic design/heroes.md §5).


## `source_id`: the object or guard it comes from. The hero's bonus comes on top of `amount`. A new level is one event, also if it is several levels at once.
static func gain(hero: AdventureHero, amount: int, source_id: int) -> Array[AdventureEvent]:
	var gained := amount * (100 + hero.stat(HeroStatIds.EXPERIENCE_PCT)) / 100
	if gained < 1:
		return []
	var level := hero.level()
	hero.experience += gained
	var events: Array[AdventureEvent] = [ExperienceGainedEvent.new(hero.player, hero.id, gained, source_id)]
	if hero.level() != level:
		events.append(HeroLevelledEvent.new(hero.player, hero.id, hero.level()))
	return events
