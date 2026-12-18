extends GutTest
## UnitAction.lookup: a table keyed by action, read along the one fallback chain (UnitAction.FALLBACK).


func test_lookup_follows_the_fallback_chain() -> void:
	assert_eq(UnitAction.lookup({UnitAction.ATTACK: "x"}, UnitAction.ATTACK_RANGED), "x")


func test_lookup_prefers_the_exact_action() -> void:
	var table := {UnitAction.ATTACK: "generic", UnitAction.ATTACK_RANGED: "ranged"}
	assert_eq(UnitAction.lookup(table, UnitAction.ATTACK_RANGED), "ranged")


func test_lookup_misses_return_null() -> void:
	assert_null(UnitAction.lookup({UnitAction.ATTACK: "x"}, UnitAction.HIT))
	assert_null(UnitAction.lookup({}, UnitAction.ATTACK))
