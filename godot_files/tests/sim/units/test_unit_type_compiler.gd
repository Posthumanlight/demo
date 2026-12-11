extends GutTest
## Unit definitions with inheritance (docs/design/units-and-stats.md §4).

var reg: StatRegistry


func before_each() -> void:
	reg = StatFixtures.registry()


func _compile(def: UnitDef) -> SimResult:
	return UnitTypeCompiler.compile(def, reg, TagFixtures.registry())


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
	assert_eq(_stat(t, StatIds.DEFENCE), 0, "default")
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
	var types := ActorTypeRegistry.new(reg, TagFixtures.registry(), UnitTypeCompiler.compile)
	var def := UnitDef.create(&"t", {StatIds.HP: 5})
	var first: UnitType = types.get_type(def).value
	var second: UnitType = types.get_type(def).value
	assert_same(first, second)


# --- Tags and abilities (tags.md, abilities.md) ---

func test_unknown_tag_is_an_error() -> void:
	var r := _compile(UnitDef.create(&"dragon", {}, _tags([&"dragon"])))
	assert_false(r.is_ok())
	assert_string_contains("\n".join(r.errors), "unknown tag 'dragon'")


func test_effective_tags_expand_grants() -> void:
	var t: UnitType = _compile(UnitDef.create(&"marine", {}, _tags([&"space_marine"]))).value
	assert_eq(t.tags, _tags([&"space_marine"]))
	assert_eq(t.effective_tags, _tags([&"human", &"infantry", &"space_marine"]))
	assert_true(t.has_tag(&"infantry"))


func _ability(id: StringName) -> AbilityDef:
	return AbilityDef.create(id, [StatModifierDef.create(StatIds.ATTACK, StatModifier.Kind.ADD, 1)])


func _ids(t: UnitType) -> Array[StringName]:
	var out: Array[StringName] = []
	for a in t.abilities:
		out.append(a.id)
	return out


func test_abilities_are_inherited_added_and_removed() -> void:
	var root := UnitDef.create(&"root")
	root.abilities = [_ability(&"a"), _ability(&"b")]
	var child := UnitDef.create(&"child", {}, [], &"", root)
	child.abilities = [_ability(&"c")]
	child.abilities_removed = _tags([&"a"])
	var grandchild := UnitDef.create(&"grandchild", {}, [], &"", child)
	assert_eq(_ids(_compile(root).value), _tags([&"a", &"b"]))
	assert_eq(_ids(_compile(child).value), _tags([&"b", &"c"]), "parent first, then added; a removed")
	assert_eq(_ids(_compile(grandchild).value), _tags([&"b", &"c"]), "inherited unchanged")


func test_same_ability_twice_is_kept_once() -> void:
	var shared := _ability(&"a")
	var root := UnitDef.create(&"root")
	root.abilities = [shared]
	var child := UnitDef.create(&"child", {}, [], &"", root)
	child.abilities = [shared]
	assert_eq(_ids(_compile(child).value), _tags([&"a"]))


func test_invalid_ability_is_an_error() -> void:
	var bad := AbilityDef.create(&"bad", [StatModifierDef.create(&"luck", StatModifier.Kind.ADD, 1)])
	var def := UnitDef.create(&"u")
	def.abilities = [bad]
	var r := _compile(def)
	assert_false(r.is_ok())
	assert_string_contains("\n".join(r.errors), "ability 'bad'")
	assert_string_contains("\n".join(r.errors), "luck")


func test_ability_condition_with_unknown_tag_is_an_error() -> void:
	var query := TagQuery.create(_tags([&"dragon"]))
	var mod := StatModifierDef.create(StatIds.ATTACK, StatModifier.Kind.PERCENT, 50,
		TagCondition.create(ConditionContext.TARGET, query))
	var def := UnitDef.create(&"u")
	def.abilities = [AbilityDef.create(&"slayer", [mod])]
	assert_string_contains("\n".join(_compile(def).errors), "dragon")