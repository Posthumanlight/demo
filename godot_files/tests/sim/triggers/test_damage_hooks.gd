extends GutTest
## Before-phase damage hooks (conditions-and-events.md §4.5, attacks-and-damage.md §4.5): pure edits of the
## pending damage, recorded in the trace and included in the preview.
## Unit 1 (side 1): 10 x attack 2 = 20 damage. Unit 2 (side 2): 5 x hp 10, defense 0.

var services: BattleServices
var state: BattleState


func before_each() -> void:
	services = BattleServices.create_default()
	state = BattleBuilder.new().map(["...."]) \
		.unit(1, Vector2i(0, 0)).with_stats({StatIds.ATTACK: 2}).count(10) \
		.unit(2, Vector2i(1, 0)).with_stats({StatIds.HP: 10}).count(5) \
		.unit(2, Vector2i(3, 0)).build()


func _request() -> DamageRequest:
	var source := state.unit(1)
	return DamageRequest.for_attack(source, state.unit(2), BasicAttack.profile_for(source))


func _dealt() -> DamageDealtEvent:
	return services.damage.deal(state, _request())[0] as DamageDealtEvent


func test_hook_changes_the_damage_and_is_traced() -> void:
	services.code_triggers.add_hook(_Scale.new(&"shield", 50))
	var dealt := _dealt()
	assert_eq(dealt.amount, 10)
	var entries := dealt.trace.from_source(&"shield")
	assert_eq(entries.size(), 1)
	assert_eq([entries[0].step, entries[0].before, entries[0].after], [&"hook", 20, 10])
	assert_eq(state.unit(2).health.total(10), 40)


func test_preview_includes_hooks() -> void:
	services.code_triggers.add_hook(_Scale.new(&"shield", 50))
	var preview := services.damage.preview(state, _request())
	assert_eq(preview.normal.amount, 10)
	assert_eq(preview.normal.trace.from_source(&"shield").size(), 1)
	assert_eq(preview.critical.amount, 15, "crit 30, then the shield halves it")


func test_preview_changes_nothing() -> void:
	services.code_triggers.add_hook(_Scale.new(&"shield", 50))
	var rng_before := state.random.to_dict()
	services.damage.preview(state, _request())
	services.damage.preview(state, _request())
	assert_eq(state.random.to_dict(), rng_before)
	assert_eq(state.unit(2).health.count, 5)


func test_cancel_removes_all_damage_without_the_minimum() -> void:
	services.code_triggers.add_hook(_Cancel.new(&"invulnerable"))
	var dealt := _dealt()
	assert_eq(dealt.amount, 0)
	assert_eq(state.unit(2).health.count, 5)
	assert_eq(dealt.trace.from_source(&"invulnerable")[0].step, &"cancel")


func test_minimum_applies_after_hooks() -> void:
	services.code_triggers.add_hook(_Scale.new(&"absorb", 0))
	var dealt := _dealt()
	assert_eq(dealt.amount, 1)
	assert_eq(dealt.trace.entries.back().step, &"minimum")


func test_owned_hooks_run_before_global_ones() -> void:
	services.code_triggers.add_hook(_Subtract.new(&"armor_plate", 5))  # global, registered first
	var shield := _Scale.new(&"shield", 50)
	shield.owner_id = 2
	services.code_triggers.add_hook(shield)
	# Owned first: 20 -> 10 -> 5. (Global first would be 20 -> 15 -> 7.)
	assert_eq(_dealt().amount, 5)


func test_dead_owners_hooks_are_ignored() -> void:
	var shield := _Scale.new(&"shield", 50)
	shield.owner_id = 3
	services.code_triggers.add_hook(shield)
	var dead := state.unit(3)
	dead.health.take_damage(1000, 1)
	state.kill_unit(dead)
	assert_eq(_dealt().amount, 20)


func test_hook_condition_filters() -> void:
	var shield := _Scale.new(&"vehicle_shield", 50)
	shield.condition = TagCondition.create(ConditionContext.TARGET, TagQuery.create([&"vehicle"]))
	services.code_triggers.add_hook(shield)
	assert_eq(_dealt().amount, 20, "the target is not a vehicle")


## Multiplies the pending damage by percent / 100.
class _Scale:
	extends DamageHook

	var percent: int

	func _init(p_id: StringName, p_percent: int) -> void:
		id = p_id
		percent = p_percent

	func adjust(pending: PendingDamage, _context: ConditionContext) -> void:
		pending.set_amount(pending.amount * percent / 100, id)


class _Subtract:
	extends DamageHook

	var amount: int

	func _init(p_id: StringName, p_amount: int) -> void:
		id = p_id
		amount = p_amount

	func adjust(pending: PendingDamage, _context: ConditionContext) -> void:
		pending.set_amount(pending.amount - amount, id)


class _Cancel:
	extends DamageHook

	func _init(p_id: StringName) -> void:
		id = p_id

	func adjust(pending: PendingDamage, _context: ConditionContext) -> void:
		pending.cancel(id)
