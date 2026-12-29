class_name GuardContact
extends ContactRule
## Neutral guards stop whoever steps next to them. Beating one gives experience.

var _battle: NeutralBattle


func _init(battle: NeutralBattle) -> void:
	_battle = battle


func met(state: AdventureState, _hero: AdventureHero, _from: Vector2i, to: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in state.index.guards_near(to):
		if not state.is_beaten(id):
			out.append(id)
	return out


func resolve(state: AdventureState, hero: AdventureHero, ids: PackedInt32Array) -> Array[AdventureEvent]:
	var events: Array[AdventureEvent] = []
	for id in ids:
		var guard := state.index.guard(id)
		events.append(GuardMetEvent.new(hero.id, id, guard.strength))
		events.append_array(_battle.fight(state, hero, guard))
		if state.is_beaten(id):
			events.append_array(HeroGrowth.gain(hero, guard.strength * state.rules.hero_growth.guard_experience_pct / 100,
					id))
	return events


func clears_the_way() -> bool:
	return true
