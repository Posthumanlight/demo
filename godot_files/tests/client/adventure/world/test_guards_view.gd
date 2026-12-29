extends GutTest
## Neutral guards on the world map as the units they are (world-map-view.md §1, §3).

const GUARD := MatchFixtures.GUARD
const CHEST_GUARD := Vector2i(13, 1)

var _rules := AdventureRules.load_default()
var _visuals := UnitVisualCatalog.load_default()
var _state: AdventureState


func before_each() -> void:
	_state = MatchFixtures.state_on(MatchFixtures.guarded_crossing(_rules), _rules)
	ArmyFixtures.set_army(_state.map.guards[0], [[&"katafractes", 3], [&"assassin", 9]])
	ArmyFixtures.set_army(_state.map.guards[1], [[&"magi_noviate", 9]])


## The map on screen, seen from close up.
func _world(visuals := _visuals) -> WorldMapView:
	var world: WorldMapView = add_child_autofree(WorldMapView.new())
	world.unit_visuals = visuals
	world.build(_state.map, _rules, MapPlaces.of_state(_state))
	world.set_view_distance(26.0)
	return world


func _guards(world: WorldMapView) -> GuardsView:
	return world.get_node("Guards") as GuardsView


func _icons_shown(world: WorldMapView) -> bool:
	return (world.get_node("Objects") as MapObjectView).is_shown(MapMarkerTheme.GUARD)


func _scene_of(guards: GuardsView, id: int) -> String:
	return guards.figure(id).find_child("Pivot", true, false).get_child(0).scene_file_path


func _rings(guards: GuardsView) -> MultiMesh:
	return (guards.get_node("Rings") as MultiMeshInstance3D).multimesh


func test_a_guard_is_its_leading_unit() -> void:
	var guards := _guards(_world())
	var other := _state.map.guards[1].id
	assert_eq(guards.ids(), PackedInt32Array([GUARD, other]))
	assert_eq(_scene_of(guards, GUARD), _visuals.visual_for(_rules.unit(&"katafractes").definition).scene.resource_path)
	assert_eq(_scene_of(guards, other), _visuals.visual_for(_rules.unit(&"magi_noviate").definition).scene.resource_path)
	assert_eq(guards.figure(GUARD).position, BoardCoords.cell_center(CHEST_GUARD))


func test_every_guard_stands_in_a_ring() -> void:
	var world := _world()
	var rings := _rings(_guards(world))
	assert_eq(rings.instance_count, 2)
	world.remove_place(GUARD)
	assert_eq(_rings(_guards(world)).instance_count, 1)


## Heroes and guards can be the same unit: the ring tells them apart.
func test_the_ring_is_no_players_colour() -> void:
	var ring := _rings(_guards(_world())).mesh
	var color := GroundMark.color_of(ring)
	assert_eq(color, WorldMapView.THEME.style_for(MapMarkerTheme.GUARD).color, "like the icon")
	for player: Color in MatchScreen.PALETTE.colors:
		var gap := Vector3(player.r - color.r, player.g - color.g, player.b - color.b).length()
		assert_gt(gap, 0.3, "too close to %s" % player)
	assert_gt((ring.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"outline"), 0.0,
			"light grey alone can't be seen on snow")


## A dozen may be in view: what heroes may cost, guards may not.
func test_guards_are_cheap() -> void:
	for part: GeometryInstance3D in _guards(_world()).find_children("*", "GeometryInstance3D", true, false):
		assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, part.name)
	for node: AnimationPlayer in _guards(_world()).find_children("*", "AnimationPlayer", true, false):
		assert_false(node.can_process())


func test_a_large_unit_fits_a_guards_place() -> void:
	var guards := _guards(_world())
	assert_almost_eq(guards.figure(GUARD).scale, Vector3.ONE * 0.7, Vector3.ONE * 0.001, "2 tiles made 1.4")
	assert_eq(guards.figure(_state.map.guards[1].id).scale, Vector3.ONE)


## Always one of the two, never both.
func test_far_away_guards_are_flat_icons() -> void:
	var world := _world()
	for step: Array in [[26.0, true], [39.0, true], [41.0, false], [38.5, false], [55.0, false], [36.0, true]]:
		world.set_view_distance(step[0])
		assert_eq([_guards(world).visible, _icons_shown(world)], [step[1], not step[1]], "distance %s" % step[0])
	world.set_view_distance(100.0)
	assert_false(_guards(world).visible)
	world.set_view_distance(26.0)
	assert_true(_guards(world).visible, "back from the strategic look")


func test_without_models_guards_stay_icons() -> void:
	var world := _world(null)
	assert_eq(_guards(world).ids().size(), 0)
	assert_true(_icons_shown(world))


func test_a_beaten_guard_disappears() -> void:
	var world := _world()
	world.remove_place(GUARD)
	assert_null(_guards(world).figure(GUARD))
	assert_eq(_guards(world).ids().size(), 1)
	assert_false(_icons_shown(world), "the other one is still a model, not an icon")


## Another player's turn, or a rewound day: guards beaten on one player's map stand on the other's.
func test_guards_come_back_after_a_rewind() -> void:
	var world := _world()
	var other := _state.map.guards[1].id
	var kept := _guards(world).figure(other)
	var won := _state.copy()
	won.beat(GUARD)
	world.set_places(MapPlaces.of_state(won))
	assert_eq(_guards(world).ids(), PackedInt32Array([other]))
	assert_same(_guards(world).figure(other), kept, "unchanged guards keep their figure")
	world.set_places(MapPlaces.of_state(_state))
	assert_not_null(_guards(world).figure(GUARD))
	assert_eq(_guards(world).ids().size(), 2)


func test_a_new_map_has_new_guards() -> void:
	var world := _world()
	world.build(AdventureMapBuilder.doc_example(_rules), _rules)
	assert_eq(_guards(world).ids().size(), 1)
	assert_eq(_guards(world).get_child_count(), 1 + 1, "one figure and the rings")


## What you see is what you tap: a figure by its head, an icon only where it lies.
func test_a_guard_is_tapped_where_it_stands() -> void:
	var world := _world()
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var stand := BoardCoords.cell_center(CHEST_GUARD)
	camera.look_at_from_position(stand + Vector3(0.0, 15.0, 10.0), stand)
	var head := camera.unproject_position(stand + Vector3.UP)
	for step: Array in [[26.0, true], [45.0, false], [30.0, true]]:
		world.set_view_distance(step[0])
		assert_eq(world.pick(camera, head) == CHEST_GUARD, step[1], "its head, distance %s" % step[0])
		assert_eq(world.pick(camera, camera.unproject_position(stand)), CHEST_GUARD, "its feet, distance %s" % step[0])
	world.set_places(MapPlaces.of_state(_state))
	assert_eq(world.pick(camera, head), CHEST_GUARD, "still, after another player's turn")
