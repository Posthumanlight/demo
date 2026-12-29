class_name MoveHeroHandler
extends AdventureOrderHandler
## Heroes walking (docs/strategic design/map-turns-and-orders.md §4): checks the submitted path step by step, then walks it.
## In every step the hero first moves, then meets armies, then visits what is there.

const Code := OrderResult.Code

var _contacts: Array[ContactRule]
var _visits: VisitService


## `visits` may be null: then nothing is picked up or claimed.
func _init(contacts: Array[ContactRule], visits: VisitService) -> void:
	_contacts = contacts
	_visits = visits


func validate(state: AdventureState, order: AdventureOrder) -> AdventureOrderResult:
	var move := order as MoveHeroOrder
	var hero := state.hero(move.hero_id)
	if hero == null:
		return AdventureOrderResult.fail(Code.UNKNOWN_HERO, "no hero %d" % move.hero_id)
	if hero.player != move.player:
		return AdventureOrderResult.fail(Code.NOT_YOUR_HERO, "hero %d belongs to player %d" % [hero.id, hero.player])
	if move.path.is_empty():
		return AdventureOrderResult.fail(Code.EMPTY_PATH, "path has no steps")
	var spent := 0
	var previous := hero.cell
	for step in move.path:
		if not GridMath.is_step(step - previous):
			return AdventureOrderResult.fail(Code.NOT_ADJACENT, "%s is not adjacent to %s" % [step, previous])
		var cost := state.step_cost(hero, previous, step)
		if cost == TileSearch.BLOCKED:
			return AdventureOrderResult.fail(Code.BLOCKED, "step %s -> %s is blocked" % [previous, step])
		spent += cost
		if spent > hero.moves:
			return AdventureOrderResult.fail(Code.OVER_BUDGET, "path costs more than the %d points left" % hero.moves)
		previous = step
	if state.is_occupied(previous, hero):
		return AdventureOrderResult.fail(Code.TILE_TAKEN, "another hero stands at %s" % previous)
	return AdventureOrderResult.ok()


func apply(state: AdventureState, order: AdventureOrder) -> Array[AdventureEvent]:
	var path := (order as MoveHeroOrder).path
	var hero := state.hero((order as MoveHeroOrder).hero_id)
	var events: Array[AdventureEvent] = []
	var from := hero.cell
	var walked: Array[Vector2i] = []
	for i in path.size():
		var previous := hero.cell
		hero.moves -= state.step_cost(hero, previous, path[i])
		hero.cell = path[i]
		walked.append(path[i])
		var met := _met(state, hero, previous)
		if not met.is_empty():
			if met.keys().any(func(rule: ContactRule) -> bool: return not rule.clears_the_way()):
				hero.moves = 0
			_step_back(state, hero, from, walked)
		var step_events: Array[AdventureEvent] = []
		var may_visit := _visits != null
		for rule in met:
			step_events.append_array(rule.resolve(state, hero, met[rule]))
			may_visit = may_visit and rule.allows_visit()
		var is_last := i == path.size() - 1 or not met.is_empty()
		if may_visit:
			step_events.append_array(_visits.arrive(state, hero, is_last))
		if (is_last or not step_events.is_empty()) and not walked.is_empty():
			events.append(HeroMovedEvent.new(hero.id, from, walked))
			from = hero.cell
			walked.clear()
		events.append_array(step_events)
		if is_last:
			break
	return events


## Everybody the hero meets on its new tile: rule -> ids.
func _met(state: AdventureState, hero: AdventureHero, previous: Vector2i) -> Dictionary[ContactRule, PackedInt32Array]:
	var out: Dictionary[ContactRule, PackedInt32Array] = {}
	for rule in _contacts:
		var ids := rule.met(state, hero, previous, hero.cell)
		if not ids.is_empty():
			out[rule] = ids
	return out


## Two heroes never stop on the same tile: a hero stopped where an own one stands goes back to the last free tile.
static func _step_back(state: AdventureState, hero: AdventureHero, from: Vector2i, walked: Array[Vector2i]) -> void:
	while not walked.is_empty() and state.is_occupied(hero.cell, hero):
		walked.pop_back()
		hero.cell = from if walked.is_empty() else walked[-1]
