class_name MatchStage
extends RefCounted
## Everything on the world map that changes during a match, as one: what stands on it, the heroes, the owners' flags. It shows a
## state, and then follows the events played on it. It changes no state.

var heroes: HeroesView

var _world: WorldMapView
var _flags: OwnerFlagsView
var _palette: SidePalette
var _visuals: HeroVisualCatalog


func _init(world: WorldMapView, p_heroes: HeroesView, flags: OwnerFlagsView, palette: SidePalette,
		visuals: HeroVisualCatalog) -> void:
	_world = world
	heroes = p_heroes
	_flags = flags
	_palette = palette
	_visuals = visuals


## Puts everything where the state has it; no hero is selected.
func show_state(state: AdventureState) -> void:
	_world.set_places(MapPlaces.of_state(state))
	heroes.build(state, _palette, _visuals)
	_flags.build(state, _palette)
	place_taps()


## Heroes can be tapped where they stand now. Call it after a walk.
func place_taps() -> void:
	_world.show_heroes(heroes.cells())


## Walks, taken pickups, beaten guards and claimed sites.
func register_animations(player: EventPlayer) -> void:
	heroes.register_animations(player)
	_flags.register_animations(player)
	player.register(ObjectTakenEvent.TYPE, func(event: ObjectTakenEvent) -> void: _world.remove_place(event.object_id))
	player.register(GuardBeatenEvent.TYPE, func(event: GuardBeatenEvent) -> void: _world.remove_place(event.guard_id))
