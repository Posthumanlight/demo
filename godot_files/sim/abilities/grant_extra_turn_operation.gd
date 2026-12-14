class_name GrantExtraTurnOperation
extends AbilityOperation
## The target takes a full extra turn right after the current turn (abilities.md §6).


func apply(ctx: RefCounted, unit: RefCounted) -> Array[BattleEvent]:
	var battle := (ctx as AbilityContext).state
	var target := unit as BattleUnit
	battle.turns.grant_extra_turn(target.id)
	return [ExtraTurnGrantedEvent.new(target.id)]
