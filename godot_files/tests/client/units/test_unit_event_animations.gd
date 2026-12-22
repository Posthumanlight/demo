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


func test_melee_attack_without_vfx_spawns_nothing() -> void:
	await _play(AttackEvent.new(1, 3, true))
	assert_eq(_spawned, [] as Array[String])


## Where unit `id`'s figure is, relative to its cell.
func _offset(id: int) -> Vector3:
	return _stage.view(id).figure().position


## Unit 1 at (0, 0) attacks unit 3 next to it (+X).
func _lunge(timing: FigureTiming) -> MeleeLunge:
	return MeleeLunge.plan(timing, 1.0, _figure(1).hit_volume(), _figure(1).top_height(), _figure(3).hit_volume())


func test_melee_attack_bumps_the_target_and_returns() -> void:
	await _play(AttackEvent.new(1, 3, true))
	assert_true(_figure(1).played(UnitAction.ATTACK_MELEE))
	var bump := 1.0 - 2.0 * FakeFigure.BODY_RADIUS + StrikeContact.BITE
	assert_almost_eq(_offset(1).x, bump, 0.02, "touching when playback moves on")
	await wait_seconds(0.4)
	assert_almost_eq(_offset(1).length(), 0.0, 0.0001)


## The view (its ring and label) stays on the cell: only the figure lunges.
func test_the_attackers_view_stays_on_its_cell() -> void:
	var home := _stage.view(1).position
	await _play(AttackEvent.new(1, 3, true))
	assert_eq(_stage.view(1).position, home)
	await wait_seconds(0.4)


func test_the_target_turns_to_its_attacker() -> void:
	_stage.view(3).face(_stage.view(3).position + Vector3(1.0, 0.0, 0.0))
	await _play(AttackEvent.new(1, 3, true))
	assert_almost_eq(absf(angle_difference(_figure(3).rotation.y, -PI / 2.0)), 0.0, 0.05, "faces -X at the strike")
	await wait_seconds(0.4)


func test_a_ranged_attack_does_not_turn_the_target() -> void:
	var yaw := _figure(2).rotation.y
	await _play(AttackEvent.new(1, 2, false))
	assert_almost_eq(_figure(2).rotation.y, yaw, 0.0001)


## Attack clip: 0.7 s with strikes at 0.2 s (reach 0.5) and 0.4 s (reach 0.6), in close from 0.05 s to 0.5 s.
func _two_strikes(attacker_id: int) -> FigureTiming:
	var timing := FigureTiming.new(0.7, 0.4, 0.7)
	timing.add_strike(0.2, Vector3(0.0, 0.6, 0.2), Vector3(0.0, 0.6, 0.5))
	timing.add_strike(0.4, Vector3(0.0, 0.6, 0.3), Vector3(0.0, 0.6, 0.6))
	timing.lunge_in = 0.05
	timing.lunge_out = 0.5
	_figure(attacker_id).timing = timing
	return timing


func test_playback_moves_on_at_the_last_strike_with_the_weapon_in_the_target() -> void:
	var lunge := _lunge(_two_strikes(1))
	var started := Time.get_ticks_msec()
	await _play(AttackEvent.new(1, 3, true))
	assert_almost_eq((Time.get_ticks_msec() - started) / 1000.0, 0.4, 0.08)
	assert_almost_eq(_offset(1).x, lunge.offset_at(0.4), 0.02)
	await wait_seconds(0.5)
	assert_almost_eq(_offset(1).length(), 0.0, 0.0001, "stepped back on its own")


## Each strike plays the effect where the weapon meets the body, and the target recoils from it.
func test_every_strike_plays_its_effect_and_knocks_the_target() -> void:
	_two_strikes(1)
	_unit_vfx(&"u1", {UnitAction.ATTACK_MELEE: VfxFixtures.def(false, false, true)})
	_play(AttackEvent.new(1, 3, true))
	await wait_seconds(0.12)
	assert_eq(_spawned, [] as Array[String], "not before the first strike")
	await wait_seconds(0.15)
	assert_eq(_spawned, ["Impact"] as Array[String])
	var near_side := _stage.view(3).position + Vector3(-FakeFigure.BODY_RADIUS, 0.6, 0.0)
	assert_almost_eq(_spawned_at["Impact"].distance_to(near_side), 0.0, 0.01, "on the target's near side")
	assert_not_null(_stage.view(3)._knock_tween, "knocked at the first strike already")
	assert_false(_figure(3).played(UnitAction.HIT), "the hit clip belongs to the damage, at the last strike")
	await wait_seconds(0.25)
	assert_eq(_spawned, ["Impact", "Impact"] as Array[String])
	await wait_seconds(0.4)


## An effect's hold doesn't delay the target's reaction.
func test_a_melee_effects_hold_does_not_hold_playback() -> void:
	var effect := VfxFixtures.def(false, false, true)
	effect.impact_hold_seconds = 1.0
	_unit_vfx(&"u1", {UnitAction.ATTACK_MELEE: effect})
	var started := Time.get_ticks_msec()
	await _play(AttackEvent.new(1, 3, true))
	assert_lt((Time.get_ticks_msec() - started) / 1000.0, 0.5)
	await wait_seconds(0.4)


## A later move owns the view; the rest of the lunge only brings the figure back over it.
func test_an_attacker_that_moves_while_stepping_back_ends_on_its_new_cell() -> void:
	_two_strikes(1)
	await _play(AttackEvent.new(1, 3, true))
	var elsewhere := _stage.position_for(1, Vector2i(0, 1))
	_stage.view(1).position = elsewhere
	await wait_seconds(0.5)
	assert_eq(_stage.view(1).position, elsewhere)
	assert_almost_eq(_offset(1).length(), 0.0, 0.0001)


func test_an_attacker_removed_while_stepping_back_is_left_alone() -> void:
	_two_strikes(1)
	await _play(AttackEvent.new(1, 3, true))
	_stage.take_view(1).free()
	await wait_seconds(0.5)
	assert_eq(_stage.get_child_count(), 2)


func test_an_attacker_removed_before_its_strike_does_not_hang_playback() -> void:
	_two_strikes(1)
	var done := [false]
	var run := func() -> void:
		await _play(AttackEvent.new(1, 3, true))
		done[0] = true
	run.call()
	await wait_seconds(0.1)
	_stage.take_view(1).free()
	await wait_seconds(0.5)
	assert_true(done[0])


func test_damage_plays_hit_on_the_target() -> void:
	await _play(DamageDealtEvent.new(1, 2, 5, false, 0))
	assert_true(_figure(2).played(UnitAction.HIT))


## Every figure kind recoils from its damager, clip or not.
func test_damage_knocks_the_target_away_from_its_source() -> void:
	_figure(2).timing = FigureTiming.none()
	_play(DamageDealtEvent.new(1, 2, 5, false, 0))
	_stage.view(2)._knock_tween.custom_step(UnitView.KNOCK_OUT_SECONDS)
	assert_almost_eq(_offset(2).distance_to(Vector3(UnitView.KNOCK, 0.0, 0.0)), 0.0, 0.001)
	await wait_seconds(0.4)
	assert_almost_eq(_offset(2).length(), 0.0, 0.0001)


## Damage from a commander, a trigger without a source, or the unit itself has no direction.
func test_damage_without_a_source_on_the_board_does_not_knock() -> void:
	for source: int in [DamageDealtEvent.NO_SOURCE, 99, 2]:
		_play(DamageDealtEvent.new(source, 2, 5, false, 0))
		assert_null(_stage.view(2)._knock_tween, "source %d" % source)
		await wait_seconds(0.4)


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
