extends GutTest
## Pyrolance on screen (docs/design/vfx.md §3): an ability whose visual reaches to the end of its area lays its
## effect along the whole line, and one whose hits land together plays them side by side.

const LANCE := &"lance"
const ONE_BY_ONE := &"one_by_one"

var _state: BattleState
var _stage: UnitsView
var _factory: FakeFigureFactory
var _player: BattleEventPlayer
## The frame in which each damage number appeared.
var _popup_frames: Array[int] = []


## Unit 1 (side 1) at (0,0); hostiles 2 and 3 on its row at (2,0) and (4,0).
func before_each() -> void:
	_state = BattleBuilder.new().map(["............", "............"]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(2, 0)).unit(2, Vector2i(4, 0)).build()
	_factory = FakeFigureFactory.new()
	_stage = UnitsView.new()
	add_child_autofree(_stage)
	_stage.build(_state, SidePalette.new(), _factory)
	_popup_frames.clear()
	_stage.child_entered_tree.connect(func(node: Node) -> void:
		if node is Label3D:
			_popup_frames.append(Engine.get_process_frames()))
	_player = BattleEventPlayer.new()
	UnitEventAnimations.register(_player, _stage, VfxFixtures.battle_vfx(_stage, [_visual(LANCE, true), _visual(ONE_BY_ONE, false)]))


static func _visual(id: StringName, as_beam: bool) -> AbilityVisualDef:
	var effect := VfxFixtures.def(false, false, false)
	effect.beam = VfxFixtures.beam_scene()
	var visual := VfxFixtures.ability_visual(id, effect)
	visual.cell_piece = null
	visual.to_area_end = as_beam
	visual.hits_together = as_beam
	return visual


static func _row(from_x: int, to_x: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(from_x, to_x + 1):
		cells.append(Vector2i(x, 0))
	return cells


static func _used(id: StringName, aim: Vector2i, affected: Array[int], cells: Array[Vector2i]) -> AbilityUsedEvent:
	return AbilityUsedEvent.new(1, id, AbilityTarget.at_cell(aim), affected, cells)


## The use of `id` on both hostiles: unit 2 is hurt, unit 3 dies.
static func _volley(id: StringName) -> Array[BattleEvent]:
	return [_used(id, Vector2i(1, 0), [2, 3], _row(1, 10)),
		DamageDealtEvent.new(1, 2, 5, false, 1), UnitHealthChangedEvent.new(2, 7, 1),
		DamageDealtEvent.new(1, 3, 6, false, 1), UnitHealthChangedEvent.new(3, 0, 0), UnitDiedEvent.new(3, 1)]


## Plays the use of an ability on nobody and returns where its beam started and ended.
func _beam_of(id: StringName, aim: Vector2i, cells: Array[Vector2i]) -> Array[Vector3]:
	var ends: Array[Vector3] = []
	var events: Array[BattleEvent] = [_used(id, aim, [], cells)]
	_player.play(events)
	var deadline := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < deadline:
		var beams := _stage.get_children().filter(func(n: Node) -> bool: return n is VfxBeam)
		if not beams.is_empty():
			var beam := beams[0] as VfxBeam
			ends.append(beam.position)
			ends.append(beam.position + beam.basis.z * (beam.get_node("Ray") as Node3D).scale.z)
			break
		await get_tree().process_frame
	await wait_seconds(0.1)
	return ends


func test_the_beam_runs_level_to_the_far_edge_of_the_line() -> void:
	var chest := EventAnimation.chest(_stage.view(1))
	var ends := await _beam_of(LANCE, Vector2i(2, 0), _row(1, 10))
	assert_eq(ends.size(), 2)
	if ends.size() == 2:
		assert_almost_eq(ends[0].distance_to(chest), 0.0, 0.001, "from her chest (the crown, once she thrusts)")
		assert_almost_eq(ends[1].distance_to(Vector3(11.0, chest.y, chest.z)), 0.0, 0.001, "not just to the aimed tile")


func test_a_line_with_no_free_cell_gives_a_beam_up_to_the_wall() -> void:
	var chest := EventAnimation.chest(_stage.view(1))
	var ends := await _beam_of(LANCE, Vector2i(5, 0), [])
	assert_eq(ends.size(), 2)
	if ends.size() == 2:
		assert_almost_eq(ends[1].distance_to(Vector3(1.0, chest.y, chest.z)), 0.0, 0.001, "to the edge of her own tile")


func test_other_abilities_still_end_at_the_aimed_tile() -> void:
	var ends := await _beam_of(ONE_BY_ONE, Vector2i(2, 0), _row(1, 10))
	assert_eq(ends.size(), 2)
	if ends.size() == 2:
		assert_almost_eq(ends[1].distance_to(Vector3(2.5, AbilityAnimation.AIM_LIFT, 0.5)), 0.0, 0.001)


func test_hits_land_together() -> void:
	await _player.play(_volley(LANCE))
	var frames := _popup_frames
	assert_eq(frames.size(), 2, "a number for each target")
	if frames.size() == 2:
		assert_eq(frames[0], frames[1], "in the same frame")
	for id: int in [2, 3]:
		assert_true(_factory.figures[id].played(UnitAction.HIT), "unit %d flinches" % id)
	assert_string_contains(_stage.view(2).label_text(), "x7")
	assert_false(_stage.has_unit(3), "the dead stack left the board")


func test_without_the_flag_hits_come_one_after_another() -> void:
	await _player.play(_volley(ONE_BY_ONE))
	var frames := _popup_frames
	assert_eq(frames.size(), 2)
	if frames.size() == 2:
		assert_gt(frames[1], frames[0])


## What follows waits for every target, and a reaction to the hits is not one of them.
func test_playback_moves_on_when_every_target_is_done() -> void:
	var events := _volley(LANCE)
	var reaction := DamageDealtEvent.new(2, 1, 3, false, 0)
	reaction.depth = 1
	events.append(reaction)
	await _player.play(events)
	var frames := _popup_frames
	assert_eq(frames.size(), 3)
	if frames.size() == 3:
		assert_gt(frames[2], frames[1], "the reaction plays after the volley")
	assert_true(_factory.figures[1].played(UnitAction.HIT))


func test_a_single_target_plays_as_always() -> void:
	var events: Array[BattleEvent] = [_used(LANCE, Vector2i(1, 0), [2], _row(1, 10)),
		DamageDealtEvent.new(1, 2, 5, false, 1), UnitHealthChangedEvent.new(2, 7, 1)]
	await _player.play(events)
	assert_eq(_popup_frames.size(), 1)
	assert_string_contains(_stage.view(2).label_text(), "x7")


func test_pyrolance_ships_as_a_beam_whose_hits_land_together() -> void:
	var visual := AbilityVisualCatalog.load_default().visual_for(&"pyrolance")
	assert_not_null(visual)
	if visual == null:
		return
	assert_true(visual.to_area_end and visual.hits_together)
	assert_eq(visual.vfx.id, &"pyrolance")
	assert_not_null(visual.vfx.beam)
	assert_null(visual.vfx.travel, "no projectile")
