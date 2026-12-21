extends GutTest
## MeleeLunge: how far a melee attacker steps toward its target and when (docs/art/unit-models.md).

const HOME := Vector3(0.5, 0.0, 0.5)
const EAST := Vector3(1.5, 0.0, 0.5)
const SOUTH_EAST := Vector3(1.5, 0.0, 1.5)


func _timing(impact: float, reach := 0.0, lunge_in := -1.0, lunge_out := -1.0) -> FigureTiming:
	var timing := FigureTiming.new(1.0, impact, 1.0)
	timing.reach = reach
	timing.lunge_in = lunge_in
	timing.lunge_out = lunge_out
	return timing


func test_without_a_reach_the_lunge_is_the_generic_bump() -> void:
	assert_almost_eq(MeleeLunge.advance(1.0, 0.0, 0.15), 1.0 * MeleeLunge.LUNGE_SHARE, 0.0001)


func test_reach_closes_the_gap_to_the_targets_body_plus_a_bite() -> void:
	# The Assassin's right thrust (0.728 m at its figure's scale) at an adjacent Assassin (radius 0.148).
	assert_almost_eq(MeleeLunge.advance(1.0, 0.728, 0.148), 1.0 - 0.148 - 0.728 + MeleeLunge.BITE, 0.0001)


func test_a_diagonal_neighbour_needs_a_longer_step() -> void:
	var orthogonal := MeleeLunge.advance(1.0, 0.728, 0.148)
	var diagonal := MeleeLunge.advance(sqrt(2.0), 0.728, 0.148)
	assert_almost_eq(diagonal - orthogonal, sqrt(2.0) - 1.0, 0.0001)


func test_a_reach_longer_than_the_gap_stays_home() -> void:
	assert_eq(MeleeLunge.advance(1.0, 2.0, 0.15), 0.0)


func test_the_step_never_closes_more_than_the_max_share() -> void:
	assert_almost_eq(MeleeLunge.advance(4.0, 0.1, 0.1), 4.0 * MeleeLunge.MAX_SHARE, 0.0001)


func test_generic_schedule_steps_in_at_the_impact_and_strikes_at_the_peak() -> void:
	var lunge := MeleeLunge.plan(_timing(0.4), HOME, EAST, 0.15)
	assert_almost_eq(lunge.step_in_at, 0.4, 0.0001)
	assert_almost_eq(lunge.strike_at, 0.4 + MeleeLunge.LUNGE_SECONDS, 0.0001)
	assert_almost_eq(lunge.step_out_at, lunge.strike_at, 0.0001)
	assert_almost_eq(lunge.peak.distance_to(HOME.lerp(EAST, MeleeLunge.LUNGE_SHARE)), 0.0, 0.0001)


func test_no_clip_steps_in_at_once() -> void:
	var lunge := MeleeLunge.plan(FigureTiming.none(), HOME, EAST, 0.15)
	assert_eq(lunge.step_in_at, 0.0)
	assert_almost_eq(lunge.strike_at, MeleeLunge.LUNGE_SECONDS, 0.0001)


func test_a_lunge_window_follows_the_clip() -> void:
	var lunge := MeleeLunge.plan(_timing(0.75, 0.728, 0.19, 0.9), HOME, EAST, 0.148)
	assert_almost_eq(lunge.step_in_at, 0.19, 0.0001)
	assert_almost_eq(lunge.strike_at, 0.75, 0.0001)
	assert_almost_eq(lunge.step_out_at, 0.9, 0.0001)
	assert_almost_eq(lunge.peak.distance_to(HOME + Vector3(MeleeLunge.advance(1.0, 0.728, 0.148), 0.0, 0.0)), 0.0,
		0.0001)


func test_the_step_back_never_starts_before_the_strike() -> void:
	var lunge := MeleeLunge.plan(_timing(0.75, 0.728, 0.19, 0.5), HOME, EAST, 0.148)
	assert_almost_eq(lunge.step_out_at, 0.75, 0.0001)


func test_the_peak_lies_on_the_ground_line_to_the_target() -> void:
	var raised := SOUTH_EAST + Vector3(0.0, 2.0, 0.0)
	var lunge := MeleeLunge.plan(_timing(0.4, 0.5), HOME, raised, 0.2)
	var step := MeleeLunge.advance(sqrt(2.0), 0.5, 0.2)
	assert_almost_eq(lunge.peak.distance_to(HOME + (SOUTH_EAST - HOME).normalized() * step), 0.0, 0.0001)


func test_a_target_on_the_same_spot_gives_no_step() -> void:
	assert_eq(MeleeLunge.plan(_timing(0.4), HOME, HOME, 0.2).peak, HOME)
