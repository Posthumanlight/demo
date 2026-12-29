class_name MatchScreenDriver
extends RefCounted
## Plays on a MatchScreen by tapping and pressing buttons, like a player (test-only). Needs OptionsFixture, which hides GUT's own
## window.

const SCENE := preload("res://client/adventure/match/match_screen.tscn")

var screen: MatchScreen
var _test: GutTest


## Puts a match on this map on screen; its first curtain is up. `screens`: other windows than the shipped ones.
func _init(test: GutTest, map: AdventureMapDef, rules: AdventureRules, screens: InteractionScreens = null) -> void:
	_test = test
	screen = SCENE.instantiate()
	screen.setup(map, rules)
	screen.screens = screens
	test.add_child_autofree(screen)
	heroes().step_seconds = 0.002


func heroes() -> HeroesView:
	return screen.get_node("Heroes") as HeroesView


func hud() -> MatchHud:
	return screen.get_node("Hud") as MatchHud


func objects() -> MapObjectView:
	return screen.get_node("World/Objects") as MapObjectView


func route() -> RouteView:
	return screen.get_node("Route") as RouteView


func rig() -> CameraRig:
	return screen.get_node("CameraRig") as CameraRig


## The map as the playing player knows it.
func state() -> AdventureState:
	return screen.services.engine.view_of(screen.adventure, screen.hot_seat.player())


## Everything on screen that can be read.
func text() -> String:
	return UiDriver.text_of(screen)


## The window, menu or question the player sees; null without one. Of two, the one in front.
func window() -> ModalPanel:
	var seen: Array = windows()
	return seen.back() if not seen.is_empty() else null


func windows() -> Array:
	return screen.find_children("*", "CanvasLayer", true, false).filter(func(found: CanvasLayer) -> bool:
		return found is ModalPanel and found.visible and not found.is_queued_for_deletion())


## Of the open window, if there is one: it covers everything else.
func press(button_text: String) -> void:
	await _test.wait_process_frames(2)
	var button := UiDriver.button(window() if window() != null else screen as Node, button_text)
	_test.assert_not_null(button, "no button '%s'" % button_text)
	if button != null:
		UiDriver.press(button)
	await _test.wait_process_frames(2)


## Lifts the curtain and waits until the player can play.
func start_turn() -> void:
	await press("Start turn")
	await settle()


func end_turn() -> void:
	await press("End turn")


## Waits until nothing moves any more, or a window waits for the player.
func settle() -> void:
	for i in 2000:
		if not screen.is_busy() or (window() != null and not _is_acting(window())):
			break
		await _test.wait_process_frames(1)
	await _test.wait_process_frames(2)


static func _is_acting(panel: ModalPanel) -> bool:
	return panel is InteractionScreen and (panel as InteractionScreen).is_acting()


## Brings a tile to the middle of the screen, close up, and taps what is seen there, `height` tiles above its ground. Things in
## front may hide the ground, as in the game.
func tap(cell: Vector2i, height := 0.0) -> void:
	rig().glide_to(BoardCoords.cell_center(cell), 24.0)
	rig().snap()
	await _test.wait_process_frames(2)
	var camera := screen.get_node("Camera3D") as Camera3D
	UiDriver.click(screen.get_viewport(), camera.unproject_position(BoardCoords.cell_center(cell) + Vector3.UP * height))
	await _test.wait_process_frames(2)


## Puts the selected hero at a thing's visit tile, without walking there, and taps it: its window opens.
func visit(object_id: int) -> void:
	var item := state().index.object(object_id)
	state().hero(heroes().selected()).cell = state().index.object_def(object_id).entrance_cell(item.anchor)
	await tap(item.anchor)


## Shows the selected hero again after a test has changed it.
func hero_changed() -> void:
	hud().show_hero(state(), heroes().selected())
	await _test.wait_process_frames(2)


## Walks the selected hero to a tile, through every window on the way.
func go(cell: Vector2i) -> void:
	await tap(cell)
	await tap(cell)
	await settle()
	while window() != null:
		window().close()
		await settle()
