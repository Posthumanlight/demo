class_name MatchWindows
extends RefCounted
## Opens the windows of a player's turn (docs/ui/match-screen.md §4) and tells them what they are about. Every method waits until
## the window is closed.

## What is being shown right now, for windows that sum it up; the one who plays the events sets it.
var events: Array[AdventureEvent] = []

var _screens: InteractionScreens
## Every window is a child of it.
var _parent: Node
## Callable(hero_id: int) -> InteractionContext, for the player whose turn it is.
var _context_of: Callable


func _init(screens: InteractionScreens, parent: Node, context_of: Callable) -> void:
	_screens = screens
	_parent = parent
	_context_of = context_of


## Windows that events open.
func register(player: EventPlayer) -> void:
	player.register(ScreenOpenedEvent.TYPE, func(event: ScreenOpenedEvent) -> void:
		await open_place(event.hero_id, event.object_id, event.screen))
	player.register(GuardMetEvent.TYPE, _on_guard_met)
	player.register(HeroesMetEvent.TYPE, _on_heroes_met)


## The window of a thing the hero stands at.
func open_place(hero_id: int, object_id: int, screen: StringName) -> void:
	var context: InteractionContext = _context_of.call(hero_id)
	context.object_id = object_id
	for event in events:
		if event is ResourceGainedEvent and (event as ResourceGainedEvent).object_id == object_id:
			var gained := event as ResourceGainedEvent
			context.gained[gained.resource] = context.gained.get(gained.resource, 0) + gained.amount
		elif event is ExperienceGainedEvent and (event as ExperienceGainedEvent).source_id == object_id:
			context.experience += (event as ExperienceGainedEvent).amount
	await _screens.open(_parent, screen, context).closed


## What a hero knows and may learn.
func open_talents(hero_id: int) -> void:
	await _screens.open(_parent, &"talents", _context_of.call(hero_id)).closed


func open_kingdom() -> void:
	await _screens.open(_parent, &"kingdom", _context_of.call(0)).closed


func _on_guard_met(event: GuardMetEvent) -> void:
	var context: InteractionContext = _context_of.call(event.hero_id)
	context.guard_id = event.guard_id
	await _screens.open(_parent, &"guard", context).closed


func _on_heroes_met(event: HeroesMetEvent) -> void:
	var context: InteractionContext = _context_of.call(event.hero_id)
	context.other_id = event.other_id
	await _screens.open(_parent, &"heroes_met", context).closed
