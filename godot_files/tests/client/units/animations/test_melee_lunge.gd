extends GutTest
## MeleeLunge: when a melee attacker steps toward its target, how far for each strike, and when it steps back
## (docs/art/unit-models.md). How far a strike needs is StrikeContact's business (test_strike_contact.gd).

const RADIUS := 0.15
const TOP := 1.3
const FRAME := 1.0 / 60.0


func _body(radius := RADIUS) -> HitVolume:
	return HitVolume.new().add(Vector3.ZERO, Vector3(0.0, TOP, 0.0), radius)


func _tip(reach: float) -> Vector3:
	return Vector3(0.0, 0.7, reach)


## A 1.3 s attack; `strikes`: [seconds, reach] pairs.
func _timing(strikes: Array, lunge_in := -1.0, lunge_out := -1.0) -> FigureTiming:
	var timing := FigureTiming.new(1.3, 0.4, 1.3)
	for strike: Array in strikes:
		timing.add_strike(strike[0], _tip(strike[1] - 0.3), _tip(strike[1]))
	timing.lunge_in = lunge_in
	timing.lunge_out = lunge_out
	return timing


func _plan(timing: FigureTiming, distance := 1.0, target := _body()) -> MeleeLunge:
	return MeleeLunge.plan(timing, distance, _body(), TOP, target)


## The step that sinks a weapon of `reach` one bite into a body of `radius`, `distance` away.
func _needed(reach: float, distance := 1.0, radius := RADIUS) -> float:
	return distance - radius - reach + StrikeContact.BITE


func test_every_strike_has_its_own_step_reached_exactly_at_the_strike() -> void:
	var lunge := _plan(_timing([[0.4, 0.73], [0.75, 0.84]], 0.2, 0.9))
	assert_eq(lunge.strike_count(), 2)
	assert_almost_eq(lunge.offset_at(0.4), _needed(0.73), 0.004)
	assert_almost_eq(lunge.offset_at(0.75), _needed(0.84), 0.004)


func test_the_window_starts_the_step_and_the_step_back() -> void:
	var lunge := _plan(_timing([[0.4, 0.73], [0.75, 0.84]], 0.2, 0.9))
	assert_eq(lunge.offset_at(0.0), 0.0)
	assert_eq(lunge.offset_at(0.2), 0.0, "still home when the window opens")
	assert_between(lunge.offset_at(0.3), 0.01, _needed(0.73) - 0.01, "on the way")
	assert_almost_eq(lunge.offset_at(0.9), _needed(0.84), 0.004, "in close until the window closes")
	assert_almost_eq(lunge.offset_at(1.3), 0.0, 0.0001, "home when the clip ends")
	assert_almost_eq(lunge.duration, 1.3, 0.0001)


func test_the_step_is_smooth() -> void:
	var lunge := _plan(_timing([[0.4, 0.73], [0.75, 0.84]], 0.2, 0.9), sqrt(2.0))
	var previous := 0.0
	for i in ceili(lunge.duration / FRAME) + 1:
		var offset := lunge.offset_at(i * FRAME)
		assert_lt(absf(offset - previous), 0.09, "no jump at %.2f s" % (i * FRAME))
		previous = offset


func test_farther_and_bigger_targets_change_the_step() -> void:
	var timing := _timing([[0.4, 0.73]], 0.2, 0.9)
	assert_almost_eq(_plan(timing, sqrt(2.0)).offset_at(0.4), _needed(0.73, sqrt(2.0)), 0.004)
	assert_almost_eq(_plan(timing, 1.5, _body(0.7)).offset_at(0.4), _needed(0.73, 1.5, 0.7), 0.004)


func test_a_long_weapon_steps_back() -> void:
	assert_lt(_plan(_timing([[0.4, 1.1]], 0.2, 0.9)).offset_at(0.4), -0.1)


func test_the_step_back_never_starts_before_the_last_strike() -> void:
	var lunge := _plan(_timing([[0.75, 0.73]], 0.2, 0.5))
	assert_almost_eq(lunge.offset_at(0.75), _needed(0.73), 0.004)


func test_a_window_that_closes_late_still_leaves_time_to_step_back() -> void:
	var lunge := _plan(_timing([[0.75, 0.73]], 0.2, 1.3))
	assert_almost_eq(lunge.duration, 1.3 + MeleeLunge.LUNGE_SECONDS, 0.0001)


func test_strikes_without_a_window_step_in_just_before_the_first() -> void:
	var lunge := _plan(_timing([[0.6, 0.73]]))
	assert_eq(lunge.offset_at(0.3), 0.0)
	assert_almost_eq(lunge.offset_at(0.6), _needed(0.73), 0.004)


## No strikes (a block, a clip without marks): the attacker bumps the target with its own front.
func test_without_strikes_the_attacker_bumps_the_target_at_the_impact() -> void:
	var lunge := _plan(_timing([]))
	assert_eq(lunge.strike_count(), 1)
	assert_eq(lunge.offset_at(0.4), 0.0, "leaves at the clip's impact")
	assert_gt(lunge.strike_times[0], 0.4 + MeleeLunge.LUNGE_SECONDS - 0.0001)
	assert_almost_eq(lunge.offset_at(lunge.strike_times[0]), _needed(RADIUS), 0.004, "its front touches the target's")
	assert_almost_eq(lunge.offset_at(lunge.duration), 0.0, 0.0001)


func test_no_clip_bumps_at_once() -> void:
	var lunge := MeleeLunge.plan(FigureTiming.none(), 1.0, _body(0.35), 0.7, _body(0.35))
	assert_almost_eq(lunge.strike_times[0], MeleeLunge.LUNGE_SECONDS, 0.0001)


func test_a_longer_bump_takes_longer_instead_of_going_faster() -> void:
	var lunge := MeleeLunge.plan(FigureTiming.none(), 1.5 * sqrt(2.0), _body(0.35), 0.7, _body(0.35))
	assert_gt(lunge.strike_times[0], MeleeLunge.LUNGE_SECONDS)
	assert_almost_eq(lunge.strike_times[0], lunge.offset_at(lunge.strike_times[0]) / MeleeLunge.LUNGE_SPEED, 0.0001)


## A unit may have several attack clips, each with footwork for its own step: the one nearest to the step needed plays.
func test_picks_the_clip_made_for_the_nearest_step() -> void:
	var options: Array[FigureTiming] = []
	for step: float in [0.0, 0.3, 0.7]:
		var timing := _timing([[0.4, 0.8]], 0.2, 0.9)
		timing.step = step
		options.append(timing)
	var reach_step := func(distance: float) -> float: return _needed(0.8, distance)
	for wanted: Array in [[1.0, 0], [1.35, 1], [1.7, 2], [3.0, 2]]:
		assert_eq(MeleeLunge.choose(options, wanted[0], _body()), wanted[1], "a step of %.2f" % reach_step.call(wanted[0]))


func test_one_clip_or_none_needs_no_choice() -> void:
	var none: Array[FigureTiming] = []
	assert_eq(MeleeLunge.choose(none, 1.0, _body()), 0)
	var one: Array[FigureTiming] = [_timing([])]
	assert_eq(MeleeLunge.choose(one, 1.0, _body()), 0, "a clip without strikes")
