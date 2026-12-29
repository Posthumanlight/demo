class_name TalentOffers
extends RefCounted
## Which talents a hero may choose from (docs/strategic design/hero-talents.md §2). Worked out from the match's seed, the hero and
## how many talents it knows, so the offer stays the same however long the player waits. The rule of the order, the window and the
## HUD all ask here.

## Keeps these rolls apart from others that start from the same seed.
const SALT := 0x54414C45


## Those that need something the hero knows first. Empty while no level is waiting for a choice, or if nothing is left to learn.
static func of(state: AdventureState, hero: AdventureHero) -> Array[TalentDef]:
	var out: Array[TalentDef] = []
	if hero.open_choices() < 1:
		return out
	var deeper: Array[TalentDef] = []
	var fresh: Array[TalentDef] = []
	for id in state.rules.talent_ids():
		var talent := state.rules.talent(id)
		if not hero.talents.has(id) and talent.requires.all(hero.talents.has):
			(fresh if talent.requires.is_empty() else deeper).append(talent)
	var growth := state.rules.hero_growth
	var places := growth.offers_deeper + growth.offers_new
	var from_deeper := mini(deeper.size(), maxi(growth.offers_deeper, places - fresh.size()))
	var random := state.random_for(SALT, hero.id, hero.talents.size())
	_draw(deeper, from_deeper, random, out)
	_draw(fresh, mini(fresh.size(), places - from_deeper), random, out)
	return out


## Moves `count` different ones from the pool to the offer, by weight.
static func _draw(pool: Array[TalentDef], count: int, random: MapGenRandom, out: Array[TalentDef]) -> void:
	for i in count:
		out.append(pool.pop_at(random.pick(PackedInt32Array(pool.map(func(talent: TalentDef) -> int: return talent.weight)))))
