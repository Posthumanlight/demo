class_name TriggerServices
extends RefCounted
## The battle services trigger actions and ability operations may use. Changing state goes through these,
## never around them.

var damage: DamageService
var stat_changes: StatChangeService
## The AbilityService, so operations can run as trigger actions. Typed RefCounted: AbilityService builds
## AbilityContexts, which hold a TriggerServices, so naming it here would close a script cycle (CLAUDE.md
## leak traps). Cast it where used.
var abilities: RefCounted


func _init(p_damage: DamageService, p_stat_changes: StatChangeService, p_abilities: RefCounted = null) -> void:
	damage = p_damage
	stat_changes = p_stat_changes
	abilities = p_abilities
