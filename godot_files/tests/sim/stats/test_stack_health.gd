extends GutTest
## Stack math of docs/design/units-and-stats.md §1.


func test_new_stack_is_full() -> void:
	var h := StackHealth.new(8, 12)
	assert_eq(h.count, 8)
	assert_eq(h.top_hp, 12)
	assert_eq(h.starting_count, 8)
	assert_eq(h.total(12), 96)


func test_design_doc_example() -> void:
	var h := StackHealth.new(8, 12)
	assert_eq(h.take_damage(57, 12), 4, "killed")
	assert_eq(h.count, 4)
	assert_eq(h.top_hp, 3)


func test_damage_within_top_creature_kills_nobody() -> void:
	var h := StackHealth.new(3, 10)
	assert_eq(h.take_damage(9, 10), 0)
	assert_eq(h.top_hp, 1)


func test_overkill_kills_the_stack() -> void:
	var h := StackHealth.new(3, 10)
	assert_eq(h.take_damage(500, 10), 3)
	assert_true(h.is_dead())
	assert_eq(h.total(10), 0)


func test_heal_only_restores_top_creature() -> void:
	var h := StackHealth.new(4, 10)
	h.take_damage(15, 10)  # 25 left: 3 creatures, top 5
	assert_eq(h.heal(100, 10), 5)
	assert_eq(h.count, 3)
	assert_eq(h.top_hp, 10)


func test_heal_does_nothing_for_dead_stack() -> void:
	var h := StackHealth.new(1, 10)
	h.take_damage(10, 10)
	assert_eq(h.heal(5, 10), 0)
	assert_true(h.is_dead())


func test_resurrect_revives_up_to_starting_count() -> void:
	var h := StackHealth.new(4, 10)
	h.take_damage(25, 10)  # 15 left: 2 creatures, top 5
	assert_eq(h.resurrect(12, 10), 1)  # 27: 3 creatures, top 7
	assert_eq(h.top_hp, 7)
	assert_eq(h.resurrect(1000, 10), 1)
	assert_eq(h.count, 4)
	assert_eq(h.top_hp, 10)


func test_resurrect_brings_back_a_dead_stack() -> void:
	var h := StackHealth.new(2, 10)
	h.take_damage(20, 10)
	assert_eq(h.resurrect(10, 10), 1)
	assert_false(h.is_dead())


func test_max_hp_increase_shifts_top_creature() -> void:
	var h := StackHealth.new(8, 12)
	h.take_damage(57, 12)  # 4 left, top 3
	h.on_max_hp_changed(12, 17)
	assert_eq(h.top_hp, 8)
	assert_eq(h.total(17), 59)


func test_max_hp_decrease_never_kills() -> void:
	var h := StackHealth.new(4, 17)
	h.take_damage(15, 17)  # top 2
	h.on_max_hp_changed(17, 12)
	assert_eq(h.count, 4)
	assert_eq(h.top_hp, 1)


func test_max_hp_decrease_clamps_full_creature_to_new_max() -> void:
	var h := StackHealth.new(2, 12)
	h.on_max_hp_changed(12, 7)
	assert_eq(h.top_hp, 7)
