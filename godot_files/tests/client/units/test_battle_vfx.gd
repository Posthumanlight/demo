extends GutTest
## BattleVfx: which effect a unit's attack or an ability plays, the unit's own before the defaults.

var _host: Node3D


func before_each() -> void:
	_host = Node3D.new()
	add_child_autofree(_host)


func _visual(slots: Dictionary) -> UnitVisualDef:
	var visual := UnitVisualDef.new()
	visual.vfx.assign(slots)
	return visual


func test_unit_slot_wins_over_default() -> void:
	var own := VfxDef.new()
	var vfx := VfxFixtures.battle_vfx(_host)
	assert_eq(vfx.attack_vfx(_visual({UnitAction.ATTACK_RANGED: own}), UnitAction.ATTACK_RANGED), own)


func test_ranged_falls_back_to_default_shot() -> void:
	var vfx := VfxFixtures.battle_vfx(_host)
	assert_eq(vfx.attack_vfx(_visual({}), UnitAction.ATTACK_RANGED).id, &"test_vfx")


func test_melee_has_no_default() -> void:
	assert_null(VfxFixtures.battle_vfx(_host).attack_vfx(_visual({}), UnitAction.ATTACK_MELEE))


func test_null_visual_uses_defaults() -> void:
	assert_eq(VfxFixtures.battle_vfx(_host).attack_vfx(null, UnitAction.ATTACK_RANGED).id, &"test_vfx")


func test_ability_visual_from_the_catalog() -> void:
	var bolt := VfxFixtures.ability_visual(&"bolt", VfxDef.new())
	assert_eq(VfxFixtures.battle_vfx(_host, [bolt]).ability_visual(&"bolt"), bolt)


func test_ability_falls_back_to_default_visual() -> void:
	var visual := VfxFixtures.battle_vfx(_host).ability_visual(&"quake")
	assert_not_null(visual)
	assert_null(visual.vfx)
	assert_not_null(visual.cell_piece)


func test_shipped_defaults_shoot_spark_and_flash_cells() -> void:
	var vfx := BattleVfx.create_default(_host)
	assert_eq(vfx.attack_vfx(null, UnitAction.ATTACK_RANGED).id, &"default_shot")
	assert_eq(vfx.attack_vfx(null, UnitAction.ATTACK_MELEE).id, &"melee_hit")
	assert_not_null(vfx.ability_visual(&"no_such_ability").cell_piece)
