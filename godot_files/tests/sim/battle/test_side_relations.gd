extends GutTest


func test_same_side_is_friendly() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2]))
	assert_true(r.is_friendly(1, 1))
	assert_false(r.is_hostile(1, 1))


func test_different_sides_without_alliance_are_hostile() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2, 3]))
	assert_true(r.is_hostile(1, 2))
	assert_true(r.is_hostile(2, 3))
	assert_true(r.is_hostile(3, 1))


func test_alliance_makes_sides_friendly_but_not_the_third() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2, 3]), [PackedInt32Array([1, 2])])
	assert_true(r.is_friendly(1, 2))
	assert_true(r.is_friendly(2, 1))
	assert_true(r.is_hostile(1, 3))
	assert_true(r.is_hostile(3, 2))


func test_two_alliances() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2, 3, 4]),
		[PackedInt32Array([1, 3]), PackedInt32Array([2, 4])])
	assert_true(r.is_friendly(1, 3))
	assert_true(r.is_friendly(4, 2))
	assert_true(r.is_hostile(1, 2))


func test_side_ids_are_sorted() -> void:
	var r := SideRelations.new(PackedInt32Array([3, 1, 2]))
	assert_eq(r.side_ids(), PackedInt32Array([1, 2, 3]))


func test_validate_rejects_side_in_two_alliances() -> void:
	var errors := SideRelations.validate_alliances([PackedInt32Array([1, 2]), PackedInt32Array([2, 3])])
	assert_eq(errors.size(), 1)


func test_validate_accepts_disjoint_alliances() -> void:
	var errors := SideRelations.validate_alliances([PackedInt32Array([1, 2]), PackedInt32Array([3, 4])])
	assert_eq(errors.size(), 0)


func test_alliance_helpers_for_one_plus_two_versus_three() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2, 3]), [PackedInt32Array([2, 1])])
	assert_eq(r.alliance_sides(1), PackedInt32Array([1, 2]))
	assert_eq(r.alliance_sides(2), PackedInt32Array([1, 2]))
	assert_eq(r.alliance_sides(3), PackedInt32Array([3]))
	var groups := r.alliances()
	assert_eq(groups.size(), 2)
	assert_eq(groups[0], PackedInt32Array([1, 2]))
	assert_eq(groups[1], PackedInt32Array([3]))


func test_alliances_are_ordered_by_smallest_side() -> void:
	var r := SideRelations.new(PackedInt32Array([1, 2, 3, 4]), [PackedInt32Array([4, 2])])
	var groups := r.alliances()
	assert_eq(groups, [PackedInt32Array([1]), PackedInt32Array([2, 4]), PackedInt32Array([3])])
