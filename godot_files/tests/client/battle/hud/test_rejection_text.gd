extends GutTest
## RejectionText: the player's short wording for a refused target (docs/design/combat-ui.md §4.4). The sim's own
## message stays a developer message (debug status); the tooltip shows these.

const Code := OrderResult.Code


func test_each_mapped_code_has_its_player_text() -> void:
	var want := {
		Code.UNKNOWN_TARGET: "Not a valid target",
		Code.INVALID_TARGET: "Not a valid target",
		Code.NOT_HOSTILE: "Not an enemy",
		Code.OUT_OF_RANGE: "Out of range",
		Code.NO_LINE_OF_SIGHT: "No line of sight",
		Code.NOT_ENOUGH_RESOURCE: "Can't pay the cost",
		Code.ON_COOLDOWN: "On cooldown",
		Code.ACTION_USED: "Already acted this turn",
		Code.MOVE_USED: "Already moved this turn",
		Code.NOT_ACTIVE_UNIT: "Not this unit's turn",
		Code.NO_FREE_SPACE: "No room to place it",
		Code.BATTLE_OVER: "The battle is over",
		Code.OUTSIDE_DEPLOY_ZONE: RejectionText.CANT_DEPLOY,
	}
	for code: Code in want:
		assert_eq(RejectionText.for_code(code), want[code], "code %d" % code)
		assert_eq(RejectionText.for_result(OrderResult.fail(code, "developer wording")), want[code])
	assert_eq(RejectionText.CANT_DEPLOY, "Can't deploy there")


func test_unmapped_codes_fall_back_to_a_generic_text() -> void:
	for code: Code in [Code.UNKNOWN_UNIT, Code.BLOCKED, Code.UNSUPPORTED_ORDER, Code.UNKNOWN_ABILITY]:
		assert_eq(RejectionText.for_code(code), RejectionText.FALLBACK, "code %d" % code)
	assert_eq(RejectionText.FALLBACK, "Can't do that")


func test_player_text_never_shows_the_developer_message() -> void:
	var result := OrderResult.fail(Code.NO_LINE_OF_SIGHT, "no line of sight to unit 3")
	assert_eq(RejectionText.for_result(result), "No line of sight")


func test_an_attack_plan_that_searched_for_a_spot_says_it_cannot_reach_one() -> void:
	for code: Code in [Code.OUT_OF_RANGE, Code.NO_LINE_OF_SIGHT]:
		var plan := _failed_plan(code)
		assert_eq(RejectionText.for_attack_plan(plan, true), RejectionText.NO_ATTACK_POSITION, "code %d" % code)
		assert_eq(RejectionText.for_attack_plan(plan, false), RejectionText.for_code(code), "could not move")
	assert_eq(RejectionText.NO_ATTACK_POSITION, "Can't reach an attack position")


func test_an_attack_plan_refused_outright_keeps_its_code_text() -> void:
	assert_eq(RejectionText.for_attack_plan(_failed_plan(Code.NOT_HOSTILE), true), "Not an enemy")
	assert_eq(RejectionText.for_attack_plan(_failed_plan(Code.INVALID_TARGET), true), "Not a valid target")


func _failed_plan(code: Code) -> AttackPlanner.Plan:
	var plan := AttackPlanner.Plan.new()
	plan.ok = false
	plan.code = code
	plan.message = "developer wording"
	return plan
