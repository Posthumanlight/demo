class_name TalentText
extends RefCounted
## Talents in the player's words.


## "Logistics I, Diplomacy I", in the order learned; "none" without any.
static func known(hero: AdventureHero, rules: AdventureRules) -> String:
	var names := hero.talents.map(func(id: StringName) -> String: return rules.talent(id).display_name)
	return ", ".join(names) if not names.is_empty() else "none"
