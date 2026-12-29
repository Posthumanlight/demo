class_name MatchText
extends RefCounted
## What the match screen tells the player in words: about a route, and why turns changed. No Nodes.

const AGAIN := "Tap again to go"
const TIRED := "No movement left today"
const NO_WAY := "No way there"


## What lies at the end of a route and what happens on the way, a line each.
static func route(way: HeroRoute, state: AdventureState, target: Vector2i, mode: AdventureMatch.Mode) -> String:
	var days := way.days()
	var lines := PackedStringArray(["%s · %s" % [place(state, target), "today" if days == 1 else "%d days" % days]])
	for step in way.stops:
		if way.stops[step] is HeroContact:
			lines.append("Another army defends the land on the way." if mode == AdventureMatch.Mode.SEQUENTIAL
					else "Another army defends the land on the way: going there ends simultaneous turns.")
			break
	for step in way.stops:
		# The last one is no surprise if the player asked for that guard.
		var asked_for := step == way.path.size() - 1 and state.map.guard_at(target) != null
		if way.stops[step] is GuardContact and not asked_for:
			lines.append("There is a fight on the way.")
			break
	lines.append(AGAIN if way.today_steps > 0 else TIRED)
	return "\n".join(lines)


## The name of what a hero would visit or meet on a tile, else the land.
static func place(state: AdventureState, cell: Vector2i) -> String:
	var guard := state.map.guard_at(cell)
	if guard != null and not state.is_beaten(guard.id):
		return "Guard: %s" % ArmyText.guard(state.map, state.rules, guard)
	for id in state.index.visited_at(cell):
		if not state.is_taken(id):
			return state.index.object_def(id).display_name
	return state.rules.terrain(state.map.terrain_id_at(cell)).display_name


## Why `player` has to play the day again.
static func clash(found: TurnClash, player: int, state: AdventureState) -> String:
	var other := found.other(player)
	if found.kind == TurnClash.Kind.ORDER:
		return "You and player %d got in each other's way." % other
	if found.kind == TurnClash.Kind.TERRITORY:
		var region := state.map.regions[state.map.territories[found.id].region]
		return "Your army and player %d's met in %s." % [other, region.name]
	var what := "the guard" if state.index.guard(found.id) != null else state.index.object_def(found.id).display_name
	return "You and player %d both went for this: %s." % [other, what]


## The curtain's text for the news a player gets; empty when there is nothing to say beforehand.
static func news(events: Array, player: int, state: AdventureState) -> String:
	var lines := PackedStringArray()
	for event: AdventureEvent in events:
		if event is TurnsClashedEvent:
			lines.append(clash((event as TurnsClashedEvent).clash, player, state))
	if not lines.is_empty():
		lines.append("Your day starts again. From now on turns go one after another, until everybody votes to play all at once.")
		return "\n".join(lines)
	for event: AdventureEvent in events:
		if event is TurnModeChangedEvent:
			return "Everybody has voted: all players play at the same time again." \
					if (event as TurnModeChangedEvent).mode == AdventureMatch.Mode.SIMULTANEOUS \
					else "Two armies got in each other's way. Turns go one after another now, until everybody votes to play all at once."
	return ""
