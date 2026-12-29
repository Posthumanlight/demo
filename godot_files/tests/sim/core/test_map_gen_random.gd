extends GutTest
## Drawing by weight and without repeats (MapGenRandom).


func test_pick_follows_the_weights() -> void:
	var random := MapGenRandom.new(1)
	var counts := [0, 0, 0, 0]
	for i in 4000:
		counts[random.pick(PackedInt32Array([10, 0, 60, 30]))] += 1
	assert_eq(random.draws, 4000, "one roll each")
	assert_eq(counts[1], 0)
	for i: int in [0, 2, 3]:
		assert_almost_eq(counts[i], [400, 0, 2400, 1200][i], 120)


func test_draw_takes_each_once() -> void:
	var random := MapGenRandom.new(1)
	var firsts := {}
	for i in 200:
		var drawn := random.draw([&"a", &"b", &"c"], 2)
		assert_eq(drawn.size(), 2)
		assert_ne(drawn[0], drawn[1])
		firsts[drawn[0]] = true
	assert_eq(firsts.size(), 3)
	assert_eq(random.draw([&"a"], 5), [&"a"], "no more than there are")
