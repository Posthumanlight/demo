extends GutTest
## The event animations choreograph figures from battle events (UnitEventAnimations.register).

var _state: BattleState
var _stage: UnitsView
var _factory: FakeFigureFactory
var _player: BattleEventPlayer
## Names of the nodes added to the stage (VFX pieces: Launch, Travel, Impact, Cell).
var _spawned: Array[String] = []
## Where each spawned node entered the stage (one-shot pieces free themselves soon after).
var _spawned_at: Dictionary[String, Vector3] = {}


func before_each() -> void:
	_state = BattleBuilder.new().map(["......", "......"]) \
		.unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)).unit(2, Vector2i(1, 0)).build()
	_factory = FakeFigureFactory.new()
	_stage = UnitsView.new()
	add_child_autofree(_stage)
	_stage.build(_state, SidePalette.new(), _factory)
	_spawned.clear()
	_spawned_at.clear()
	_stage.child_entered_tree.connect(_record)
	_player = BattleEventPlayer.new()
	var bolt := VfxFixtures.ability_visual(&"bolt", VfxFixtures.def())
	UnitEventAnimations.register(_player, _stage, VfxFixtures.battle_vfx(_stage, [bolt]))


func _record(node: Node) -> void:
	var name_text := String(node.name)
	for phase in ["Launch", "Travel", "Impact", "Cell"]:
		if name_text.contains(phase):
			_spawned.append(phase)
			_spawned_at[phase] = (node as Node3D).position


func _unit_vfx(type_id: StringName, slots: Dictionary) -> void:
	var visual := UnitVisualDef.new()
	visual.unit_id = type_id
	visual.vfx.assign(slots)
	_factory.visuals[type_id] = visual


func _play(event: BattleEvent) -> void:
	var events: Array[BattleEvent] = [event]
	await _player.play(events)


func _figure(id: int) -> FakeFigure:
	return _factory.figures[id]


func test_registrar_covers_unit_events() -> void:
	for type in [UnitMovedEvent.TYPE, AttackEvent.TYPE, DamageDealtEvent.TYPE, UnitHealthChangedEvent.TYPE,
			UnitDiedEvent.TYPE, UnitRevivedEvent.TYPE, AbilityUsedEvent.TYPE]:
		assert_true(_player.has_handler(type), type)


func test_one_view_per_unit_at_its_footprint() -> void:
	assert_eq(_stage.get_child_count(), 3)
	assert_eq(_stage.view(1).position, _stage.position_for(1, Vector2i(0, 0)))
	assert_string_contains(_stage.view(1).label_text(), "x")


func test_move_toggles_locomotion_and_ends_on_the_path_end() -> void:
	var path: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1)]
	await _play(UnitMovedEvent.new(1, Vector2i(0, 0), path))
	assert_eq(_figure(1).calls, ["moving:true", "moving:false"])
	assert_eq(_stage.view(1).position, _stage.position_for(1, Vector2i(1, 1)))
	assert_almost_eq(_figure(1).rotation.y, PI / 2.0, 0.0001, "faces its last step (+X)")


func test_ranged_attack_without_visual_uses_default_shot_and_cleans_up() -> void:
	await _play(AttackEvent.new(1, 2, false))
	assert_true(_figure(1).played(UnitAction.ATTACK_RANGED))
	assert_eq(_spawned, ["Launch", "Travel", "Impact"] as Array[String])
	await wait_seconds(0.15)
	assert_eq(_stage.get_child_count(), 3, "the pieces are gone")
	assert_almost_eq(_figure(1).rotation.y, PI / 2.0, 0.0001, "faces the target")


func test_ranged_attack_plays_the_units_own_vfx() -> void:
	_unit_vfx(&"u1", {UnitAction.ATTACK_RANGED: VfxFixtures.def(false, false, true)})
	await _play(AttackEvent.new(1, 2, false))
	assert_eq(_spawned, ["Impact"] as Array[String], "the unit's impact-only effect, not the default shot")
	assert_almost_eq(_spawned_at["Impact"].distance_to(EventAnimation.chest(_stage.view(2))), 0.0, 0.0001)


func test_melee_attack_plays_impact_vfx_at_lunge_peak() -> void:
	_unit_vfx(&"u1", {UnitAction.ATTACK_MELEE: VfxFixtures.def(false, false, true)})
	var home := _stage.view(1).position
	await _play(AttackEvent.new(1, 3, true))
	assert_eq(_spawned, ["Impact"] as Array[String])
	assert_almost_eq(_spawned_at["Impact"].distance_to(EventAnimation.chest(_stage.view(3))), 0.0, 0.0001)
	await wait_seconds(MeleeLunge.LUNGE_SECONDS + 0.1)
	assert_eq(_stage.view(1).position, home)


func test_melee_attack_without_vfx_spawns_nothing() -> void:
	await _play(AttackEvent.new(1, 3, true))
	assert_eq(_spawned, [] as Array[String])


## Playback moves on at the strike (the damage plays while the attacker is close); it steps back on its own.
func test_melee_attack_lunges_and_returns_home() -> void:
	var home := _stage.view(1).position
	await _play(AttackEvent.new(1, 3, true))
	assert_true(_figure(1).played(UnitAction.ATTACK_MELEE))
	assert_almost_eq(_stage.view(1).position.distance_to(home.lerp(_stage.view(3).position, MeleeLunge.LUNGE_SHARE)),
		0.0, 0.001, "still at the peak when playback moves on")
	await wait_seconds(MeleeLunge.LUNGE_SECONDS + 0.1)
	assert_eq(_stage.view(1).position, home)


## Attack clip: 0.6 s, steps in at 0.05 s, strikes at 0.3 s, steps back at 0.45 s; the weapon reaches 0.3 m.
func _windowed_attack(attacker_id: int) -> FigureTiming:
	var timing := FigureTiming.new(0.6, 0.3, 0.6)
	timing.reach = 0.3
	timing.lunge_in = 0.05
	timing.lunge_out = 0.45
	_figure(attacker_id).timing = timing
	return timing


func test_melee_attack_with_a_lunge_window_holds_the_planned_peak_then_returns() -> void:
	var timing := _windowed_attack(1)
	var home := _stage.view(1).position
	var peak := MeleeLunge.plan(timing, home, _stage.view(3).position, _figure(3).body_radius()).peak
	assert_false(peak.is_equal_approx(home.lerp(_stage.view(3).position, MeleeLunge.LUNGE_SHARE)),
		"setup: the reach-aware step differs from the generic bump")
	_play(AttackEvent.new(1, 3, true))
	await wait_seconds(0.25)
	assert_almost_eq(_stage.view(1).position.distance_to(peak), 0.0, 0.001, "in close before the strike")
	await wait_seconds(0.12)
	assert_almost_eq(_stage.view(1).position.distance_to(peak), 0.0, 0.001, "still close after the strike")
	await wait_seconds(0.4)
	assert_eq(_stage.view(1).position, home)


func test_melee_attack_with_a_lunge_window_plays_its_impact_at_the_strike() -> void:
	_windowed_attack(1)
	_unit_vfx(&"u1", {UnitAction.ATTACK_MELEE: VfxFixtures.def(false, false, true)})
	_play(AttackEvent.new(1, 3, true))
	await wait_seconds(0.2)
	assert_eq(_spawned, [] as Array[String], "not before the strike")
	await wait_seconds(0.2)
	assert_eq(_spawned, ["Impact"] as Array[String])
	assert_almost_eq(_spawned_at["Impact"].distance_to(EventAnimation.chest(_stage.view(3))), 0.0, 0.0001)
	await wait_seconds(0.4)


func test_melee_playback_moves_on_at_the_strike_before_the_step_back() -> void:
	var timing := _windowed_attack(1)
	_unit_vfx(&"u1", {UnitAction.ATTACK_MELEE: VfxFixtures.def(false, false, true)})
	var home := _stage.view(1).position
	var peak := MeleeLunge.plan(timing, home, _stage.view(3).position, _figure(3).body_radius()).peak
	await _play(AttackEvent.new(1, 3, true))
	assert_eq(_spawned, ["Impact"] as Array[String], "the strike has landed")
	assert_almost_eq(_stage.view(1).position.distance_to(peak), 0.0, 0.001, "not stepped back yet")
	await wait_seconds(0.4)
	assert_eq(_stage.view(1).position, home)


## Another animation that moves the attacker owns its position: the late step back leaves it alone.
func test_a_moved_attacker_is_not_pulled_back_home() -> void:
	_windowed_attack(1)
	await _play(AttackEvent.new(1, 3, true))
	var elsewhere := _stage.position_for(1, Vector2i(0, 1))
	_stage.view(1).position = elsewhere
	await wait_seconds(0.4)
	assert_eq(_stage.view(1).position, elsewhere)


func test_an_attacker_removed_before_its_step_back_is_left_alone() -> void:
	_windowed_attack(1)
	await _play(AttackEvent.new(1, 3, true))
	_stage.take_view(1).free()
	await wait_seconds(0.4)
	assert_eq(_stage.get_child_count(), 2)


func test_damage_plays_hit_on_the_target() -> void:
	await _play(DamageDealtEvent.new(1, 2, 5, false, 0))
	assert_true(_figure(2).played(UnitAction.HIT))


func test_health_change_updates_the_label() -> void:
	await _play(UnitHealthChangedEvent.new(2, 7, 3))
	assert_string_contains(_stage.view(2).label_text(), "x7")


func test_death_with_a_clip_removes_and_frees_the_view() -> void:
	var view := _stage.view(2)
	await _play(UnitDiedEvent.new(2, 1))
	assert_false(_stage.has_unit(2))
	assert_true(_figure(2).played(UnitAction.DEATH))
	assert_true(is_instance_valid(view), "the body lingers on its last pose")
	await wait_seconds(DeathAnimation.BODY_LINGER_SECONDS + 0.1)
	assert_false(is_instance_valid(view))


func test_death_without_a_clip_squashes_the_view() -> void:
	_factory.timing = FigureTiming.none()
	_stage.build(_state, SidePalette.new(), _factory)
	var view := _stage.view(2)
	var squashed := [false]
	var watch := func() -> void:
		if is_instance_valid(view) and view.scale.y < 0.1:
			squashed[0] = true
	get_tree().process_frame.connect(watch)
	await _play(UnitDiedEvent.new(2, 1))
	get_tree().process_frame.disconnect(watch)
	assert_true(squashed[0], "squashed before it was freed")
	await wait_process_frames(2)
	assert_false(is_instance_valid(view))


func test_revive_rebuilds_the_view_from_the_event() -> void:
	await _play(UnitDiedEvent.new(2, 1))
	await _play(UnitRevivedEvent.new(2, Vector2i(4, 1), 2, 4))
	assert_true(_stage.has_unit(2))
	assert_eq(_stage.view(2).position, _stage.position_for(2, Vector2i(4, 1)))
	assert_string_contains(_stage.view(2).label_text(), "x2")
	assert_eq(_stage.view(2).scale, Vector3.ONE)
	assert_true(_figure(2).played(UnitAction.REVIVE))


func test_ability_plays_cast_on_the_caster() -> void:
	var affected: Array[int] = [2]
	var cells: Array[Vector2i] = [Vector2i(3, 0)]
	await _play(AbilityUsedEvent.new(1, &"quake", AbilityTarget.unit(2), affected, cells))
	assert_true(_figure(1).played(UnitAction.CAST))


func test_ability_with_visual_shoots_from_caster_to_target() -> void:
	var affected: Array[int] = [2]
	var cells: Array[Vector2i] = [Vector2i(3, 0)]
	await _play(AbilityUsedEvent.new(1, &"bolt", AbilityTarget.unit(2), affected, cells))
	assert_eq(_spawned, ["Launch", "Travel", "Impact", "Cell"] as Array[String])
	assert_almost_eq(_spawned_at["Impact"].distance_to(EventAnimation.chest(_stage.view(2))), 0.0, 0.0001)


func test_commander_ability_plays_impact_only() -> void:
	var affected: Array[int] = []
	var cells: Array[Vector2i] = [Vector2i(2, 1)]
	await _play(AbilityUsedEvent.new(99, &"bolt", AbilityTarget.at_cell(Vector2i(2, 1)), affected, cells))
	assert_eq(_spawned, ["Impact", "Cell"] as Array[String], "no caster on the board: no launch or travel")


func test_ability_area_spawns_one_cell_piece_per_cell_and_cleans_up() -> void:
	var affected: Array[int] = []
	var cells: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1)]
	await _play(AbilityUsedEvent.new(1, &"quake", AbilityTarget.at_cell(Vector2i(2, 1)), affected, cells))
	assert_eq(_spawned, ["Cell", "Cell"] as Array[String], "the default visual: a piece per cell, no shot")
	assert_almost_eq(_spawned_at["Cell"].distance_to(BoardCoords.cell_center(Vector2i(3, 1))), 0.05, 0.0001)
	await wait_seconds(0.15)
	assert_eq(_stage.get_child_count(), 3, "the cell pieces are gone")


## The hit lands when the bolt does: playback moves on to the damage once the projectile arrives, and the
## attacker's clip finishes on its own (no wait for the rest of the clip).
func test_attack_returns_when_the_projectile_lands() -> void:
	_factory.timing = FigureTiming.new(1.5, 0.1, 1.5)
	_stage.build(_state, SidePalette.new(), _factory)
	var started := Time.get_ticks_msec()
	await _play(AttackEvent.new(1, 2, false))
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	assert_lt(seconds, 0.1 + VfxFixtures.def().max_travel_seconds + 0.15, "returned after impact + flight")


## The damage number starts above the name label, not on top of it.
func test_damage_popup_starts_above_the_label() -> void:
	var view := _stage.view(2)
	_play(DamageDealtEvent.new(1, 2, 5, false, 0))  # not awaited: inspect the popup as it appears
	var popups := _stage.get_children().filter(func(n: Node) -> bool: return n is Label3D)
	assert_eq(popups.size(), 1)
	if popups.size() == 1:
		var popup := popups[0] as Label3D
		assert_gte(popup.position.y, view.position.y + view.label_height() + DamageAnimation.LABEL_CLEARANCE)
		assert_eq(popup.render_priority, RenderOrder.LABEL, "drawn over see-through blocks (RenderOrder)")
	await wait_seconds(DamageAnimation.POPUP_SECONDS + 0.1)
