class_name VisitContext
extends RefCounted
## One hero visiting one object: what VisitEffects and the orders given there (SiteOrderHandler) may use and do.

var state: AdventureState
var hero: AdventureHero
var object_id: int
var def: MapObjectDef
## False while the hero only passes over the visit tile.
var walk_ended: bool
## What the effects did, in order.
var events: Array[AdventureEvent] = []


func _init(p_state: AdventureState, p_hero: AdventureHero, p_object_id: int, p_walk_ended: bool) -> void:
	state = p_state
	hero = p_hero
	object_id = p_object_id
	def = p_state.index.object_def(p_object_id)
	walk_ended = p_walk_ended


## The hero's player gets something.
func gain(resource: StringName, amount: int) -> void:
	state.player(hero.player).gain(resource, amount)
	events.append(ResourceGainedEvent.new(hero.player, resource, amount, object_id))


func gain_experience(amount: int) -> void:
	events.append_array(HeroGrowth.gain(hero, amount, object_id))


## The hero's player pays for something. Expects that it can.
func pay(costs: Dictionary[StringName, int]) -> void:
	state.player(hero.player).pay(costs)
	events.append(ResourcesPaidEvent.new(hero.player, costs))


## The object is gone from the map.
func use_up() -> void:
	state.take(object_id)
	events.append(ObjectTakenEvent.new(hero.id, object_id))


## Opens a window, unless the hero only passes by.
func open_screen(screen: StringName) -> void:
	if walk_ended:
		events.append(ScreenOpenedEvent.new(hero.player, hero.id, object_id, screen))
