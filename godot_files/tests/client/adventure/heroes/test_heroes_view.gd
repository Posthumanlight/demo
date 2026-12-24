extends GutTest
## Heroes standing and walking on the world map (docs/strategic design/world-map-view.md §1).

var _rules := AdventureRules.load_default()
var _state: AdventureState
var _palette := SidePalette.new()
var _view: HeroesView


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_view = HeroesView.new()
	_view.step_seconds = 0.01
	add_child_autofree(_view)
	_view.build(_state, _palette, HeroVisualCatalog.load_default())


func test_heroes_stand_and_face() -> void:
	for hero in _state.sorted_heroes():
		var view := _view.view(hero.id)
		assert_eq(view.position, BoardCoords.cell_center(hero.cell))
		assert_eq(view.ring_color(), _palette.color_for(hero.player))
		assert_eq(view.label_text(), hero.def.display_name)
		assert_eq(view.figure().rotation.y, 0.0, "towards the camera in the south")
		assert_is(view.figure(), ModelFigure)
	assert_null(_view.view(9))
	assert_eq(_view.cells(), [Vector2i(2, 4), Vector2i(20, 7), Vector2i(28, 4)] as Array[Vector2i])


func test_unknown_hero_visual_is_a_block() -> void:
	_view.build(_state, _palette, HeroVisualCatalog.from_defs([]).value)
	assert_is(_view.view(1).figure(), BlockFigure)
	assert_eq(_view.get_child_count(), 3, "the models are gone")


func test_walk_ends_on_the_last_tile_and_stops_running() -> void:
	var player := EventPlayer.new()
	_view.register_animations(player)
	var figure := FakeFigure.new()
	_view.view(1).free()
	_view.put(1, UnitView.create(figure, 1, Color.WHITE), Vector2i(2, 4))
	watch_signals(_view)
	await player.play([HeroMovedEvent.new(1, Vector2i(2, 4), [Vector2i(3, 4), Vector2i(4, 5)])])
	assert_eq(_view.view(1).position, BoardCoords.cell_center(Vector2i(4, 5)))
	assert_almost_eq(figure.rotation.y, PI / 4.0, 0.01, "towards the south-east")
	assert_eq(figure.calls, ["moving:true", "moving:false"] as Array[String])
	assert_eq(_view.cells()[0], Vector2i(4, 5))
	assert_signal_emitted_with_parameters(_view, "walking", [1, Vector2i(2, 4), Vector2i(4, 5)])


func test_walk_of_an_unknown_hero_is_skipped() -> void:
	var player := EventPlayer.new()
	_view.register_animations(player)
	await player.play([HeroMovedEvent.new(77, Vector2i(2, 4), [Vector2i(3, 4)])])
	assert_eq(_view.cells().size(), 3)


func test_selecting() -> void:
	_view.select(2)
	assert_eq(_view.selected(), 2)
	var marker := _view.view(2).find_child("Selection", false, false) as Node3D
	assert_true(marker.is_visible_in_tree())
	_view.select(1)
	assert_eq(marker.get_parent(), _view.view(1), "there is one marker, and it walks with the hero")
	_view.select(0)
	assert_null(marker.get_parent(), "nobody is marked")
	_view.select(1)
	_view.build(_state, _palette, HeroVisualCatalog.load_default())
	assert_eq(_view.selected(), 0, "a new state starts without a choice")
	_view.select(1)
	assert_not_null(_view.view(1).find_child("Selection", false, false))


func test_strategic_look_shows_tokens() -> void:
	_view.set_strategic(true)
	var view := _view.view(1)
	var token := view.find_child("Token", false, false) as Node3D
	assert_true(token.visible)
	assert_false(view.figure().visible)
	assert_gt(token.scale.x, 1.0, "readable from far away")
	assert_eq(token.get_child_count(), 2, "two draw calls: the disc with its rim, and the letter")
	_view.build(_state, _palette, HeroVisualCatalog.load_default())
	assert_false(_view.view(1).figure().visible, "a rebuild keeps the look")
	_view.set_strategic(false)
	assert_true(_view.view(1).figure().visible)
	assert_false((_view.view(1).find_child("Token", false, false) as Node3D).visible)
