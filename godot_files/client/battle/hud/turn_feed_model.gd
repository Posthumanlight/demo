class_name TurnFeedModel
extends RefCounted
## What the turn feed shows (docs/design/combat-ui.md §5): one entry per turn still to come this round, the active
## actor first (TurnState.remaining(); no forecast of later rounds). Actors that left the battle are skipped; an
## extra turn shows its actor again. Pure: reads the state, changes nothing.


## The entries for `state`: empty before the battle starts and once it is over.
static func entries(state: BattleState) -> Array[TurnFeedEntry]:
	var out: Array[TurnFeedEntry] = []
	if not state.turns.has_started() or state.is_over():
		return out
	var remaining := state.turns.remaining()
	for i in remaining.size():
		var actor := state.actor(remaining[i])
		if actor == null:
			continue
		out.append(_entry(actor, i == 0 and state.turns.is_active(actor.id)))
	return out


static func _entry(actor: BattleActor, active: bool) -> TurnFeedEntry:
	var entry := TurnFeedEntry.new()
	entry.actor_id = actor.id
	entry.side = actor.side
	entry.label = describe_actor(actor)
	entry.initials = initials_of(actor.display_name())
	var unit := actor as BattleUnit
	entry.count = unit.health.count if unit != null else 0
	entry.is_commander = actor.is_commander()
	entry.is_active = active
	return entry


## "Assassin x10  #3" for a unit, "[Cmd] Field Commander  #7" for a commander.
static func describe_actor(actor: BattleActor) -> String:
	var unit := actor as BattleUnit
	if unit != null:
		return "%s x%d  #%d" % [unit.display_name(), unit.health.count, unit.id]
	return "[Cmd] %s  #%d" % [actor.display_name(), actor.id]


## The first letter of each of the first two words, upper-case ("Magi Noviate" -> "MN"); a one-word name gives its
## first two letters ("Assassin" -> "AS"); an empty name "?".
static func initials_of(display_name: String) -> String:
	var words := display_name.split(" ", false)
	if words.is_empty():
		return "?"
	if words.size() == 1:
		return words[0].left(2).to_upper()
	return (words[0].left(1) + words[1].left(1)).to_upper()
