extends GutTest
## The battle's seeded random generator (CLAUDE.md determinism rules).


func _sequence(r: BattleRandom, n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(r.roll_percent())
	return out


func test_same_seed_gives_the_same_sequence() -> void:
	assert_eq(_sequence(BattleRandom.new(7), 20), _sequence(BattleRandom.new(7), 20))


func test_different_seeds_differ() -> void:
	assert_ne(_sequence(BattleRandom.new(7), 20), _sequence(BattleRandom.new(8), 20))


func test_golden_values_are_stable() -> void:
	# Pinned output of Godot's PCG32 for seed 12345. If this fails after an engine upgrade, saved
	# battles and replays from older builds would no longer reproduce: treat it as a protocol change.
	assert_eq(_sequence(BattleRandom.new(12345), 6), [57, 48, 42, 21, 7, 70])


func test_rolls_stay_in_range() -> void:
	var r := BattleRandom.new(3)
	for i in 200:
		var v := r.roll(2, 4)
		assert_between(v, 2, 4)
		if v < 2 or v > 4:
			return


func test_draws_are_counted() -> void:
	var r := BattleRandom.new(1)
	assert_eq(r.draws, 0)
	r.roll_percent()
	r.roll(1, 6)
	assert_eq(r.draws, 2)
	assert_eq(r.initial_seed, 1)


func test_save_and_restore_resumes_exactly() -> void:
	var r := BattleRandom.new(99)
	_sequence(r, 5)
	var saved := JSON.parse_string(JSON.stringify(r.to_dict())) as Dictionary
	var restored := BattleRandom.from_dict(saved)
	assert_eq(restored.draws, 5)
	assert_eq(restored.initial_seed, 99)
	assert_eq(_sequence(restored, 10), _sequence(r, 10))


func test_large_seed_survives_json() -> void:
	var big := 9007199254740993  # 2^53 + 1: not representable as a double
	var r := BattleRandom.new(big)
	var restored := BattleRandom.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_eq(restored.initial_seed, big)
	assert_eq(_sequence(restored, 5), _sequence(r, 5))
