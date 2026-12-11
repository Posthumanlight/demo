class_name AbilityCooldownStep
extends TurnStartStep
## Start of turn: the actor's ability cooldowns count down by one (abilities.md §4). Registered before
## EnergyRegenStep.


func run(_state: BattleState, actor: BattleActor) -> Array[BattleEvent]:
	actor.abilities_state.tick()
	return []
