class_name NeutralBattle
extends RefCounted
## What happens when a hero has to fight a neutral guard. The seam to the tactical battle (battle-integration.md, planned).


func fight(_state: AdventureState, _hero: AdventureHero, _guard: AdventureGuard) -> Array[AdventureEvent]:
	push_error("%s must override fight()" % get_script().resource_path)
	assert(false)
	return []
