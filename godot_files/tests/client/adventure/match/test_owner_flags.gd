extends GutTest
## Flags in the players' colours on what they own (docs/strategic design/world-map-view.md §1).

var _rules := AdventureRules.load_default()
var _palette := SidePalette.new()
var _state: AdventureState
var _view: OwnerFlagsView


func before_each() -> void:
	_state = MatchFixtures.state(_rules)
	_view = add_child_autofree(OwnerFlagsView.new())
	_view.build(_state, _palette)


func test_the_start_nodes_have_flags() -> void:
	assert_eq(_view.colors(), {1: _palette.color_for(1), 3: _palette.color_for(2), 4: _palette.color_for(3)})


func test_flags_follow_claims() -> void:
	var player := EventPlayer.new()
	_view.register_animations(player)
	await player.play([SiteClaimedEvent.new(1, MatchFixtures.MINE, 1, 0)])
	assert_eq(_view.colors()[MatchFixtures.MINE], _palette.color_for(1))
	await player.play([SiteClaimedEvent.new(2, MatchFixtures.MINE, 2, 1)])
	assert_eq(_view.colors()[MatchFixtures.MINE], _palette.color_for(2))
	assert_eq(_view.colors().size(), 4)
	assert_eq(_view.get_child_count(), 1, "all flags are one draw call")


func test_flags_stand_on_the_footprint_and_hide_little() -> void:
	for id: int in _view.colors():
		var def := _state.index.object_def(id)
		var area := Rect2(_state.index.object(id).anchor, def.size)
		var at := _view.place_of(id)
		assert_true(area.has_point(Vector2(at.x, at.z)), "flag of object %d" % id)
		assert_lte(OwnerFlagsView.HEIGHT, WorldScale.max_height(at.z - area.position.y), "the height rule")
