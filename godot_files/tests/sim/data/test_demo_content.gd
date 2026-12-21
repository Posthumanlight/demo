extends GutTest
## The shipped demo data loads and behaves as docs/design/combat-map.md §14 describes.
## Regenerate with tools/generate_demo_content.gd if this fails after a data change.

const SCENARIO_PATH := "res://data/scenarios/demo_sandbox.tres"

var services := BattleServices.create_default()
var state: BattleState


func before_each() -> void:
	var scenario: BattleScenarioDef = load(SCENARIO_PATH)
	var r := BattleFactory.from_scenario(scenario, RulesData.load_default(), 1)
	assert_true(r.is_ok(), str(r.errors))
	state = r.value


func _unit_of_type(id: StringName) -> BattleUnit:
	for u in state.sorted_units():
		if u.type.id == id:
			return u
	return null


func test_map_is_16_by_12() -> void:
	assert_eq(state.grid.width, 16)
	assert_eq(state.grid.height, 12)


func test_three_sides_with_1_and_2_allied() -> void:
	assert_eq(state.relations.side_ids(), PackedInt32Array([1, 2, 3]))
	assert_true(state.relations.is_friendly(1, 2))
	assert_true(state.relations.is_hostile(1, 3))
	assert_true(state.relations.is_hostile(2, 3))


func test_wall_gaps_are_at_x3_and_x9() -> void:
	assert_true(state.grid.is_passable(Vector2i(3, 5)))
	assert_true(state.grid.is_passable(Vector2i(9, 5)))
	assert_false(state.grid.is_passable(Vector2i(4, 5)))
	assert_true(state.grid.blocks_sight(Vector2i(4, 5)), "the high wall blocks sight")


func test_low_walls_are_see_through() -> void:
	assert_false(state.grid.is_passable(Vector2i(14, 3)))
	assert_false(state.grid.blocks_sight(Vector2i(14, 3)))


func test_forest_patch_conceals() -> void:
	for y in 2:
		for x in range(12, 15):
			assert_true(state.grid.conceals(Vector2i(x, y)), "forest at (%d, %d)" % [x, y])
			assert_true(state.grid.is_passable(Vector2i(x, y)))
	assert_false(state.grid.conceals(Vector2i(11, 0)))
	assert_false(state.grid.conceals(Vector2i(15, 1)))


## Every side fields one Magi Noviate stack (6) and one Assassin stack (4), and nothing else.
func test_every_side_has_a_magi_noviate_and_an_assassin_stack() -> void:
	var by_side := {}
	for u in state.sorted_units():
		var stacks: Array = by_side.get(u.side, [])
		stacks.append("%s x%d" % [u.type.id, u.health.count])
		by_side[u.side] = stacks
	for side: int in [1, 2, 3]:
		var stacks: Array = by_side.get(side, [])
		stacks.sort()
		assert_eq(stacks, ["assassin x4", "magi_noviate x6"], "side %d" % side)
	assert_eq(state.sorted_units().size(), 6)


func test_each_side_has_one_commander_and_side_two_has_full_tactics_points() -> void:
	assert_not_null(state.commander_of(1))
	assert_not_null(state.commander_of(2))
	assert_eq(state.commander_of(1).type.id, &"field_commander")
	assert_eq(state.commander_of(2).type.id, &"tactician")
	assert_null(state.commander_of(3))
	assert_eq(state.side_pool(2, &"tactics_points").current, 15)
	assert_eq(state.side_pool(1, &"tactics_points").current, 10)


func test_objectives_three_sites_primaries_cap_and_limit() -> void:
	var obj := state.objectives
	var sites := obj.sorted_sites()
	assert_eq(sites.size(), 3)
	var cells := {}
	for s in sites:
		cells[String(s.id)] = s.cell
		assert_eq(s.owner_side, 0, "no site is owned at the start")
	assert_eq(cells, {"A": Vector2i(2, 3), "B": Vector2i(9, 6), "C": Vector2i(14, 10)})
	assert_eq(obj.primary(1).def_id, &"take_sites")
	assert_eq(obj.primary(2).def_id, &"destroy_enemy")
	assert_eq(obj.primary(3).def_id, &"take_sites")
	assert_eq(obj.vp_cap(), 60)
	assert_eq(obj.round_limit(), 8)
	assert_eq(obj.hand_size(), 2)


func test_each_side_is_dealt_two_secondaries_at_the_start() -> void:
	services.engine.start_battle(state)
	for side: int in [1, 2, 3]:
		assert_eq(state.objectives.hand(side).size(), 2, "side %d" % side)
	for s in state.objectives.sorted_sites():
		assert_eq(s.owner_side, 0)


func test_the_magi_noviate_is_in_the_sandbox() -> void:
	var magi := _unit_of_type(&"magi_noviate")
	assert_not_null(magi)
	if magi == null:
		return
	assert_eq(magi.side, 1)
	assert_eq(magi.size(), 1)
	assert_false(BasicAttack.profile_for(magi).is_melee, "a ranged caster")
	assert_true(magi.type.abilities.all(func(a: AbilityDef) -> bool: return a.kind != AbilityDef.Kind.ACTIVE),
		"no active abilities")


func test_the_assassin_is_in_the_sandbox() -> void:
	var assassin := _unit_of_type(&"assassin")
	assert_not_null(assassin)
	if assassin == null:
		return
	assert_eq(assassin.side, 1)
	assert_eq(assassin.size(), 1)
	assert_true(BasicAttack.profile_for(assassin).is_melee, "a melee striker")
	var expected := {
		StatIds.HP: 30, StatIds.ATTACK: 15, StatIds.DEFENCE: 30, StatIds.MOVEMENT: 6, StatIds.SPEED: 10,
		StatIds.CRIT_CHANCE: 25, StatIds.CRIT_MULTIPLIER: 175, StatIds.ARMOR_PENETRATION: 0,
	}
	for stat: StringName in expected:
		assert_eq(assassin.stats.value(stat), expected[stat], String(stat))
	assert_true(assassin.has_tag(&"infantry"))
	assert_true(assassin.has_tag(&"human"))
	assert_true(assassin.type.abilities.is_empty(), "no abilities")
