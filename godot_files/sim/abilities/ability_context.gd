class_name AbilityContext
extends RefCounted
## One use of an active ability, handed to its operations and amount formulas (abilities.md §3.1, §6): the
## battle, the user, the ability, its target and the services operations change state through. Built by
## AbilityService for each resolve or preview; operations never keep it.
## AbilityOperation (which AbilityDef references) receives it typed RefCounted, because this class names
## BattleState and AbilityDef: typing it there would close a script cycle (CLAUDE.md leak traps). The
## concrete operations and amount blocks, which nothing in that graph references, use this type directly.

var state: BattleState
## The unit or commander using the ability.
var user: BattleActor
var ability: AbilityDef
var target: AbilityTarget
## Damage, stat changes and (as `abilities`) the ability service itself.
var services: TriggerServices


func _init(p_state: BattleState, p_user: BattleActor, p_ability: AbilityDef, p_target: AbilityTarget,
		p_services: TriggerServices) -> void:
	state = p_state
	user = p_user
	ability = p_ability
	target = p_target
	services = p_services
