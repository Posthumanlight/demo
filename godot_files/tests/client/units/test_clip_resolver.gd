extends GutTest
## ClipResolver: semantic action -> clip, through UnitAction fallbacks, skipping clips the model lacks.

const AVAILABLE := ["Idle_12", "Talk", "Die"]


func _def(clips: Dictionary) -> UnitVisualDef:
	var def := UnitVisualDef.new()
	for action: StringName in clips:
		var spec := ClipSpec.new()
		spec.clip = clips[action]
		def.clips[action] = spec
	return def


func test_direct_mapping() -> void:
	var def := _def({UnitAction.IDLE: &"Idle_12"})
	assert_eq(ClipResolver.resolve(def, UnitAction.IDLE, PackedStringArray(AVAILABLE)).clip, &"Idle_12")


func test_ranged_attack_falls_back_to_attack() -> void:
	var def := _def({UnitAction.ATTACK: &"Talk"})
	assert_eq(ClipResolver.resolve(def, UnitAction.ATTACK_RANGED, PackedStringArray(AVAILABLE)).clip, &"Talk")
	assert_eq(ClipResolver.resolve(def, UnitAction.ATTACK_MELEE, PackedStringArray(AVAILABLE)).clip, &"Talk")


func test_cast_falls_back_to_attack() -> void:
	var def := _def({UnitAction.ATTACK: &"Talk"})
	assert_eq(ClipResolver.resolve(def, UnitAction.CAST, PackedStringArray(AVAILABLE)).clip, &"Talk")


func test_own_mapping_beats_the_fallback() -> void:
	var def := _def({UnitAction.ATTACK: &"Talk", UnitAction.CAST: &"Die"})
	assert_eq(ClipResolver.resolve(def, UnitAction.CAST, PackedStringArray(AVAILABLE)).clip, &"Die")


func test_no_mapping_and_no_fallback_is_null() -> void:
	var def := _def({UnitAction.IDLE: &"Idle_12"})
	assert_null(ClipResolver.resolve(def, UnitAction.ATTACK_RANGED, PackedStringArray(AVAILABLE)))
	assert_null(ClipResolver.resolve(def, UnitAction.HIT, PackedStringArray(AVAILABLE)))


func test_a_clip_missing_from_the_model_is_treated_as_absent() -> void:
	var def := _def({UnitAction.ATTACK_RANGED: &"Missing", UnitAction.ATTACK: &"Talk"})
	assert_eq(ClipResolver.resolve(def, UnitAction.ATTACK_RANGED, PackedStringArray(AVAILABLE)).clip, &"Talk")
	var only_missing := _def({UnitAction.ATTACK: &"Missing"})
	assert_null(ClipResolver.resolve(only_missing, UnitAction.ATTACK, PackedStringArray(AVAILABLE)))


func test_null_def_is_null() -> void:
	assert_null(ClipResolver.resolve(null, UnitAction.IDLE, PackedStringArray(AVAILABLE)))


func test_chain_lists_the_action_then_its_fallbacks() -> void:
	assert_eq(UnitAction.chain(UnitAction.ATTACK_RANGED), [UnitAction.ATTACK_RANGED, UnitAction.ATTACK])
	assert_eq(UnitAction.chain(UnitAction.IDLE), [UnitAction.IDLE])
