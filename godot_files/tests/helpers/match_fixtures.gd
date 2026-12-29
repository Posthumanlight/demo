class_name MatchFixtures
extends RefCounted
## A small three-player adventure map and matches on it (test-only). Every number the match tests use is in this picture:
##
##   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^   Territories: A = columns 1-7, B = 8-15, C = 16-25, D = 26-32 (numbers 0-3).
##   ^......^.....g$..........^.......^   1 control node (2, 2)   start of player 1 at (2, 4)
##   ^.NN...^...NN.....NNNNN..^..NN...^   2 control node (11, 2)
##   ^.NN...xx..NN.....NNNNN.xxx.NN...^   3 city (18, 2)          start of player 2 at (20, 7)
##   ^.e..$.xx$.e......NNNNN.xxx.e.$..^   4 control node (28, 2)  start of player 3 at (28, 4)
##   ^......xx.........NNNNN.xxx......^   5 pile_gold (5, 4)      6 pile_metals (9, 4)
##   ^..$$..^..$$......NNNNN..^.......^   7 gold_mine (10, 6), visited at (11, 7)
##   ^..$$..^...v........e....^.......^   8 treasure_chest (14, 1), guarded by 11 at (13, 1)
##   ^..v...^.................^.......^   9 pile_gold (30, 4)
##   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^   10 market (3, 6), visited at (3, 8)

const FEATURES: Array[String] = [
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^......^.................^.......^",
	"^......^.................^.......^",
	"^................................^",
	"^................................^",
	"^................................^",
	"^......^.................^.......^",
	"^......^.................^.......^",
	"^......^.................^.......^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
]
const TERRITORIES: Array[String] = [
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^AAAAAA^BBBBBBBBCCCCCCCCC^DDDDDDD^",
	"^AAAAAA^BBBBBBBBCCCCCCCCC^DDDDDDD^",
	"^AAAAAAABBBBBBBBCCCCCCCCCCDDDDDDD^",
	"^AAAAAAABBBBBBBBCCCCCCCCCCDDDDDDD^",
	"^AAAAAAABBBBBBBBCCCCCCCCCCDDDDDDD^",
	"^AAAAAA^BBBBBBBBCCCCCCCCC^DDDDDDD^",
	"^AAAAAA^BBBBBBBBCCCCCCCCC^DDDDDDD^",
	"^AAAAAA^BBBBBBBBCCCCCCCCC^DDDDDDD^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
]
const PILE_A := 5
const PILE_B := 6
const MINE := 7
const CHEST := 8
const PILE_D := 9
const MARKET := 10
const GUARD := 11
const MINE_ENTRANCE := Vector2i(11, 7)


static func three_homes(rules: AdventureRules) -> AdventureMapDef:
	return three_homes_builder(rules).build()


## The same, open for more objects (ids from 12 on).
static func three_homes_builder(rules: AdventureRules) -> AdventureMapBuilder:
	return AdventureMapBuilder.new(rules).features(FEATURES).territories(TERRITORIES) \
			.region(&"west", "A", 1).region(&"middle", "BC", 2).region(&"east", "D", 3) \
			.object(&"control_node", Vector2i(2, 2)).object(&"control_node", Vector2i(11, 2)) \
			.object(&"city", Vector2i(18, 2)).object(&"control_node", Vector2i(28, 2)) \
			.object(&"pile_gold", Vector2i(5, 4)).object(&"pile_metals", Vector2i(9, 4)) \
			.object(&"gold_mine", Vector2i(10, 6)).object(&"treasure_chest", Vector2i(14, 1)) \
			.object(&"pile_gold", Vector2i(30, 4)).object(&"market", Vector2i(3, 6)) \
			.guard(Vector2i(13, 1), 300, CHEST) \
			.crossing("A", "B", Rect2i(7, 3, 2, 3), Vector2i(7, 4)).link("B", "C") \
			.crossing("C", "D", Rect2i(24, 3, 3, 3), Vector2i(25, 4))


## The same with a guard in the crossing from A to B: the only way there is through a fight.
static func guarded_crossing(rules: AdventureRules) -> AdventureMapDef:
	return three_homes_builder(rules).guard(Vector2i(7, 4), 100).build()


## A new match's state on three_homes: hero n belongs to player n.
static func state(rules: AdventureRules) -> AdventureState:
	return state_on(three_homes(rules), rules)


static func state_on(map: AdventureMapDef, rules: AdventureRules, match_seed := 0) -> AdventureState:
	return AdventureMatchFactory.new_state(map, rules, match_seed).value


## The same state with no hero but one.
static func only_hero(from: AdventureState, id: int) -> AdventureState:
	var data := from.to_dict()
	data["heroes"] = (data["heroes"] as Array).filter(func(hero: Dictionary) -> bool: return hero["id"] == id)
	return AdventureState.from_dict(data, from.index).value


## A path along straight and diagonal lines through these corners, without its first tile.
static func path(corners: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(1, corners.size()):
		var at := corners[i - 1]
		while at != corners[i]:
			at += (corners[i] - at).sign()
			out.append(at)
	return out
