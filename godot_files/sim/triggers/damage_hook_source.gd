class_name DamageHookSource
extends RefCounted
## Supplies the before-phase damage hooks of a battle, already filtered (owner alive) and in listener order.
## DamageService depends only on this (TriggerRegistry implements it), which keeps it independent of
## listeners and actions.


func hooks_for(_state: BattleState) -> Array[DamageHook]:
	return []
