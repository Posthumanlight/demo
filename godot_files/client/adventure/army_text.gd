class_name ArmyText
extends RefCounted
## Armies on the adventure map in the player's words.


## "Assassin x12, Magi Noviate x5", worded like the stacks in a battle.
static func list(stacks: Array[ArmyStack], rules: AdventureRules) -> String:
	return ", ".join(stacks.map(func(stack: ArmyStack) -> String:
		return "%s x%d" % [rules.unit(stack.unit_id).display_name, stack.count]))


## Whom a neutral guard's army consists of.
static func guard(map: AdventureMapDef, rules: AdventureRules, of_guard: AdventureGuard) -> String:
	return list(GuardArmies.of(map, rules, of_guard), rules)
