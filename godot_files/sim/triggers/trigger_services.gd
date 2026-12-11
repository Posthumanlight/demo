class_name TriggerServices
extends RefCounted
## The battle services trigger actions may use. Changing state goes through these, never around them.

var damage: DamageService
var stat_changes: StatChangeService


func _init(p_damage: DamageService, p_stat_changes: StatChangeService) -> void:
	damage = p_damage
	stat_changes = p_stat_changes
