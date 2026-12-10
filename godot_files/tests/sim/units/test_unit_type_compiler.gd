extends GutTest
## Unit definitions with inheritance (docs/design/units-and-stats.md §4).

var reg: StatRegistry


func before_each() -> void:
	reg = StatFixtures.registry()


func _compile(def: UnitDef) -> SimResult:
	return UnitTypeCompiler.compile(def, reg)


func _stat(t: UnitType, id: StringName) -> int:
	return t.base_stats[reg.index_of(id)]


func _tags(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(list)
	return out


func test_root_unit() -> void:
	var def := UnitDef.create(&"trooper", {StatIds.HP: 10, StatIds.ATTACK: 3}, _tags([&"infantry", &"human"]))
	var r := _compile(def)
	assert_true(r.is_ok(), str(r.errors))
	var t: UnitType = r.value
	assert_eq(t.id, &"trooper")
	assert_eq(t.display_name, "Trooper")
	assert_eq(_stat(t, StatIds.HP), 10)
	assert_eq(_stat(t, StatIds.DEFENSE), 0, "default")
	assert_eq(t.tags, _tags([&"human", &"infantry"]), "sorted")
	assert_eq(t.movement_mode, UnitDef.MODE_GROUND)
	assert_eq(t.size, 1)


func test_three_level_chain() -> void:
	var trooper := UnitDef.create(&"trooper", {StatIds.HP: 10, StatIds.ATTACK: 3, StatIds.SPEED: 6},
		_tags([&"infantry", &"human"]), UnitDef.MODE_GROUND)
	var veteran := UnitDef.create(&"veteran", {StatIds.HP: 14}, _tags([&"veteran"]), &"", trooper)
	veteran.display_name = "Veteran"
	var rider := UnitDef.create(&"rider", {StatIds.SPEED: 9}, _tags([&"cavalry"]), &"", veteran)
	rider.tags_removed = _tags([&"infantry"])
	var t: UnitType = _compile(rider).value
	assert_eq(t.id, &"rider")
	assert_eq(t.display_name, "Rider", "own name")
	assert_eq(_stat(t, StatIds.HP), 14, "from veteran")
	assert_eq(_stat(t, StatIds.ATTACK), 3, "from trooper")
	assert_eq(_stat(t, StatIds.SPEED), 9, "own override")
	assert_eq(t.tags, _tags([&"cavalry", &"human", &"veteran"]))
	assert_eq(t.movement_mode, UnitDef.MODE_GROUND, "inherited")


func test_empty_display_name_is_inherited() -> void:
	var parent := UnitDef.create(&"p")
	parent.display_name = "Parent Name"
	var child := UnitDef.create(&"c", {}, [], &"", parent)
	child.display_name = ""
	assert_eq((_compile(child).value as UnitType).display_name, "Parent Name")


func test_child_created_without_mode_inherits_flying() -> void:
	var parent := UnitDef.create(&"p", {}, [], UnitDef.MODE_FLYING)
	var child := UnitDef.create(&"c")  # create()'s default mode must mean "inherit"
	child.parent = parent
	assert_eq((_compile(child).value as UnitType).movement_mode, UnitDef.MODE_FLYING)


func test_root_created_without_mode_is_ground() -> void:
	assert_eq((_compile(UnitDef.create(&"r")).value as UnitType).movement_mode, UnitDef.MODE_GROUND)


func test_child_can_change_movement_mode() -> void:
	var parent := UnitDef.create(&"p")
	var child := UnitDef.create(&"c", {}, [], UnitDef.MODE_FLYING, parent)
	assert_eq((_compile(child).value as UnitType).movement_mode, UnitDef.MODE_FLYING)


func test_size_and_height_default() -> void:
	var t: UnitType = _compile(UnitDef.create(&"big", {StatIds.SIZE: 3})).value
	assert_eq(t.size, 3)
	assert_eq(_stat(t, StatIds.HEIGHT), 3)


func test_parent_cycle_is_an_error() -> void:
	var a := UnitDef.create(&"a")
	var b := UnitDef.create(&"b", {}, [], &"", a)
	a.parent = b
	var r := _compile(a)
	a.parent = null  # break the reference cycle so the resources can be freed
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "cycle")


func test_unknown_stat_is_an_error() -> void:
	var r := _compile(UnitDef.create(&"x", {&"atack": 3}))
	assert_false(r.is_ok())
	assert_string_contains(r.errors[0], "atack")


func test_out_of_range_value_is_an_error() -> void:
	assert_false(_compile(UnitDef.create(&"x", {StatIds.SIZE: 4})).is_ok())
	assert_false(_compile(UnitDef.create(&"x", {StatIds.HP: 0})).is_ok())


func test_empty_id_is_an_error() -> void:
	assert_false(_compile(UnitDef.create(&"")).is_ok())


func test_registry_compiles_each_definition_once() -> void:
	var types := UnitTypeRegistry.new(reg)
	var def := UnitDef.create(&"t", {StatIds.HP: 5})
	var first: UnitType = types.get_type(def).value
	var second: UnitType = types.get_type(def).value
	assert_same(first, second)
