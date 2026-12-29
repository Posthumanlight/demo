class_name InteractionContext
extends RefCounted
## What a window on the adventure map is about: who came, where, and what came of it. Windows only read it.

var state: AdventureState
## The player who sees the window.
var player := 0
## 0 = nobody or nothing, for all of these.
var hero_id := 0
var object_id := 0
var guard_id := 0
var other_id := 0
## Resource id -> amount the visit just brought.
var gained: Dictionary[StringName, int] = {}


## The words a window's text may use in braces.
func words() -> Dictionary[String, String]:
	var hero := state.hero(hero_id)
	var other := state.hero(other_id)
	var guard := state.index.guard(guard_id)
	return {
		"hero": hero.def.display_name if hero != null else "Nobody",
		"object": object_name(),
		"owner": owner_text(),
		"army": ArmyText.guard(state.map, state.rules, guard) if guard != null else "nobody",
		"strength": str(guard.strength) if guard != null else "?",
		"other": other.def.display_name if other != null else "another hero",
		"other_player": "player %d" % other.player if other != null else "another player",
		"gained": ResourceText.list(gained, state.rules),
	}


func object_name() -> String:
	return state.index.object_def(object_id).display_name if state.index.object(object_id) != null else "Nothing here"


func owner_text() -> String:
	var owner := state.owner_of(object_id)
	if owner == 0:
		return "It belongs to nobody."
	return "It is yours." if owner == player else "It belongs to player %d." % owner
