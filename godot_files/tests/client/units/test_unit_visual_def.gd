extends GutTest
## UnitVisualDef VFX slots: action -> VfxDef, with the clips' fallback chain (docs/design/vfx.md).


func test_vfx_for_uses_the_fallback_chain() -> void:
	var visual := UnitVisualDef.new()
	var shot := VfxDef.new()
	visual.vfx = {UnitAction.ATTACK: shot}
	assert_eq(visual.vfx_for(UnitAction.ATTACK_RANGED), shot)
	assert_eq(visual.vfx_for(UnitAction.ATTACK_MELEE), shot)
	assert_null(visual.vfx_for(UnitAction.HIT))


func test_no_slots_no_vfx() -> void:
	assert_null(UnitVisualDef.new().vfx_for(UnitAction.ATTACK_RANGED))
