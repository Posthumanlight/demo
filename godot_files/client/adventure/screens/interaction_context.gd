class_name InteractionContext
extends RefCounted
## What a window on the adventure map is about: who came, where, and what came of it. Windows only read it; what they want done
## they ask for with `perform`.

var state: AdventureState
## Pictures of units; null = their initials.
var unit_visuals: UnitVisualCatalog
## The player who sees the window.
var player := 0
## 0 = nobody or nothing, for all of these.
var hero_id := 0
var object_id := 0
var guard_id := 0
var other_id := 0
## Resource id -> amount the visit just brought.
var gained: Dictionary[StringName, int] = {}
## What the visit just taught the hero.
var experience := 0
## Callable(order: AdventureOrder) -> AdventureOrderResult: gives an order and shows what came of it; await it. `state` then is
## already the new one.
var perform: Callable


## Null when the window is about no hero.
func hero() -> AdventureHero:
	return state.hero(hero_id)


## What the object offers of a kind (TradeEffect, HireEffect, ChoiceEffect); null if nothing.
func offer(type: Script) -> VisitEffect:
	return state.index.object_def(object_id).offer(type) if state.index.object(object_id) != null else null


## The words a window's text may use in braces.
func words() -> Dictionary[String, String]:
	var who := hero()
	var other := state.hero(other_id)
	var guard := state.index.guard(guard_id)
	return {
		"hero": who.def.display_name if who != null else "Nobody",
		"level": str(who.level()) if who != null else "?",
		"talents": TalentText.known(who, state.rules) if who != null else "none",
		"object": object_name(),
		"owner": owner_text(),
		"army": ArmyText.guard(state.map, state.rules, guard) if guard != null else "nobody",
		"strength": str(guard.strength) if guard != null else "?",
		"other": other.def.display_name if other != null else "another hero",
		"other_player": "player %d" % other.player if other != null else "another player",
		"gained": ResourceText.list(gained, state.rules, experience),
	}


func object_name() -> String:
	return state.index.object_def(object_id).display_name if state.index.object(object_id) != null else "Nothing here"


func owner_text() -> String:
	var owner := state.owner_of(object_id)
	if owner == 0:
		return "It belongs to nobody."
	return "It is yours." if owner == player else "It belongs to player %d." % owner
