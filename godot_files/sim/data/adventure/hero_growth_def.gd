class_name HeroGrowthDef
extends Resource
## How heroes go up levels and how much a level offers (docs/strategic design/heroes.md §5, hero-talents.md §2):
## data/adventure/hero_growth.tres.

## All the experience a hero needs for level 2, 3, …
@export var thresholds := PackedInt32Array()
## Experience for a beaten guard, in percent of its strength.
@export var guard_experience_pct := 100
## Talents offered per level: those that need something the hero knows, and those that need nothing.
@export var offers_deeper := 2
@export var offers_new := 2


func level_at(experience: int) -> int:
	var level := 1
	for threshold in thresholds:
		level += int(experience >= threshold)
	return level


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if thresholds.is_empty():
		errors.append("hero growth: no levels")
	var before := 0
	for threshold in thresholds:
		if threshold <= before:
			errors.append("hero growth: every level must need more experience than the one before")
			break
		before = threshold
	if guard_experience_pct < 0:
		errors.append("hero growth: experience for guards must be >= 0 percent")
	if offers_deeper < 0 or offers_new < 0 or offers_deeper + offers_new < 1:
		errors.append("hero growth: a level must offer at least one talent")
	return errors
