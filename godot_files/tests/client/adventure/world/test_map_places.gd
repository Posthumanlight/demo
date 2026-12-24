extends GutTest
## Which things stand where on the world map, before and during a match (docs/strategic design/world-map-view.md §1).

const THEME := preload("res://client/adventure/map_marker_theme.tres")

var _rules := AdventureRules.load_default()


func test_a_map_shows_everything_and_stand_in_heroes() -> void:
	var places := MapPlaces.of_map(MatchFixtures.three_homes(_rules), _rules)
	assert_eq(places.areas(&"gold_mine"), [Rect2i(10, 6, 2, 1)] as Array[Rect2i])
	assert_eq(places.areas(&"pile_gold"), [Rect2i(5, 4, 1, 1), Rect2i(30, 4, 1, 1)] as Array[Rect2i])
	assert_eq(places.areas(MapMarkerTheme.GUARD), [Rect2i(13, 1, 1, 1)] as Array[Rect2i])
	assert_eq(places.areas(MapMarkerTheme.HERO),
			[Rect2i(2, 4, 1, 1), Rect2i(20, 7, 1, 1), Rect2i(28, 4, 1, 1)] as Array[Rect2i])
	assert_eq(places.areas(&"farm"), [] as Array[Rect2i])


func test_state_places_leave_out_what_is_gone() -> void:
	var state := MatchFixtures.state(_rules)
	state.take(MatchFixtures.PILE_A)
	state.beat(MatchFixtures.GUARD)
	var places := MapPlaces.of_state(state)
	assert_eq(places.ids(&"pile_gold"), PackedInt32Array([MatchFixtures.PILE_D]))
	assert_false(places.keys().has(MapMarkerTheme.GUARD))
	assert_false(places.keys().has(MapMarkerTheme.HERO), "heroes walk, so somebody else draws them")


func test_removing() -> void:
	var places := MapPlaces.of_state(MatchFixtures.state(_rules))
	assert_eq(places.remove(MatchFixtures.PILE_A), &"pile_gold")
	assert_eq(places.ids(&"pile_gold"), PackedInt32Array([MatchFixtures.PILE_D]))
	assert_eq(places.remove(MatchFixtures.PILE_D), &"pile_gold")
	assert_false(places.keys().has(&"pile_gold"))
	assert_eq(places.remove(MatchFixtures.PILE_D), &"", "it is gone already")


func test_removing_a_place_touches_only_its_kind() -> void:
	var places := MapPlaces.of_state(MatchFixtures.state(_rules))
	var view: MapObjectView = add_child_autofree(MapObjectView.new())
	view.build(places, THEME)
	var before := view.get_children()
	view.update(places.remove(MatchFixtures.PILE_A))
	assert_eq(view.count(&"pile_gold"), 1)
	assert_eq(view.get_children().filter(func(node: Node) -> bool: return not before.has(node)).size(), 2,
			"blocks and letters of the piles are new")
	assert_eq(view.get_child_count(), before.size())
	view.update(places.remove(MatchFixtures.PILE_D))
	assert_eq(view.count(&"pile_gold"), 0)
	assert_eq(view.get_child_count(), before.size() - 2, "nothing is left of the last one")
