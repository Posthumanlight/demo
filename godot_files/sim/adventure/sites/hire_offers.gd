class_name HireOffers
extends RefCounted
## What a mercenary camp has this week and what it costs (docs/strategic design/armies.md §2). Which units is worked out from the
## match's seed, the camp and the week; the state only knows how many were hired. The rule of the order and the camp's window
## both ask here.

## Keeps these rolls apart from others that start from the same seed.
const SALT := 0x48495245


## The unit types on offer with how many are left; 0 = hired out. Empty for anything but a camp.
static func of(state: AdventureState, object_id: int) -> Array[ArmyStack]:
	var out: Array[ArmyStack] = []
	var camp := state.index.object_def(object_id).offer(HireEffect) as HireEffect
	if camp == null:
		return out
	var random := state.random_for(SALT, object_id, state.week())
	for id: StringName in random.draw(state.rules.unit_ids(), camp.types):
		out.append(ArmyStack.create(id, maxi(0, state.rules.units_for(id, camp.worth) - state.hired(object_id, id))))
	return out


## How many of a unit are left; 0 also if it isn't on offer.
static func left(state: AdventureState, object_id: int, unit_id: StringName) -> int:
	for stack in of(state, object_id):
		if stack.unit_id == unit_id:
			return stack.count
	return 0


## Gold for one creature, for this hero: rounded up, at least 1.
static func price(rules: AdventureRules, hero: AdventureHero, unit_id: StringName) -> int:
	return maxi(1, (rules.unit_price(unit_id) * (100 - hero.stat(HeroStatIds.HIRE_DISCOUNT_PCT)) + 99) / 100)
