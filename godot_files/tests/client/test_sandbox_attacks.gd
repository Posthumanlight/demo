extends GutTest
## End-to-end attacks in the real sandbox scene, on a small controlled scenario
## (tap enemy -> preview -> tap again -> move if needed, attack; animations from events).
##
##   0 1 2 3 4 5 6 7
## 0 . . . G . . . .     R  unit 1, side 1: 10 shooters (attack 3, range 4)
## 1 . R . . . . . .     W  unit 2, side 1: 2 walkers (2x2, melee, attack 12, move 4)
## 2 . . . . T . . .     T  unit 3, side 2: 6 targets (hp 14, defense 2)
## 3 . W W . . . . .     G  unit 4, side 2: 1 gunship-like stack (hp 45, defense 4)
## 4 . W W . . . . .

const SCENE := preload("res://client/battle/battle_sandbox.tscn")

var sandbox: BattleSandbox
var controller: SandboxController
var camera: Camera3D


func before_each() -> void:
	sandbox = SCENE.instantiate()
	sandbox.scenario = BattleBuilder.new().map(["........", "........", "........", "........", "........", "........"]) \
		.unit(1, Vector2i(1, 1)).with_stats({StatIds.ATTACK: 3, StatIds.ATTACK_RANGE: 4}).count(10) \
		.unit(1, Vector2i(1, 3), 2, 4).with_stats({StatIds.ATTACK: 12, StatIds.HP: 60}).count(2) \
		.unit(2, Vector2i(4, 2)).with_stats({StatIds.HP: 14, StatIds.DEFENSE: 2}).count(6) \
		.unit(2, Vector2i(3, 0)).with_stats({StatIds.HP: 45, StatIds.DEFENSE: 4}).count(1) \
		.scenario()
	add_child_autofree(sandbox)
	await wait_process_frames(2)
	controller = sandbox.get_node("SandboxController")
	camera = sandbox.get_node("Camera3D")


func _tap(cell: Vector2i) -> void:
	var screen := camera.unproject_position(BoardCoords.cell_center(cell))
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen
		controller._unhandled_input(e)


func _hud_status() -> String:
	return (sandbox.get_node("SandboxHud") as SandboxHud)._status.text


func test_tap_enemy_previews_then_attacks() -> void:
	var target := sandbox.state.unit(3)
	_tap(Vector2i(1, 1))
	_tap(Vector2i(4, 2))
	assert_eq(target.health.count, 6, "first tap on an enemy only previews")
	# 30 damage, defense 2: floor(30 * 100 / 102) = 29 of 84 HP -> 2 killed.
	assert_string_contains(_hud_status(), "29 dmg, kills 2 of 6")
	_tap(Vector2i(4, 2))
	await wait_seconds(1.5)
	assert_eq(target.health.count, 4)
	assert_eq(sandbox.state.unit(1).anchor, Vector2i(1, 1), "a ranged unit in range doesn't move")


func test_killing_a_stack_removes_it_from_board_and_view() -> void:
	var units_view := sandbox.get_node("UnitsView") as UnitsView
	assert_true(units_view.has_unit(4))
	_tap(Vector2i(1, 1))
	for i in 2:  # 28 damage per volley against 45 HP
		_tap(Vector2i(3, 0))
		_tap(Vector2i(3, 0))
		await wait_seconds(1.5)
	assert_null(sandbox.state.unit(4))
	assert_not_null(sandbox.state.corpse(4))
	assert_false(units_view.has_unit(4))
	assert_eq(sandbox.state.occupancy.unit_at(Vector2i(3, 0)), OccupancyMap.EMPTY)


func test_melee_unit_walks_up_to_its_target_before_attacking() -> void:
	var walker := sandbox.state.unit(2)
	var target := sandbox.state.unit(3)
	_tap(Vector2i(1, 3))
	_tap(Vector2i(4, 2))
	_tap(Vector2i(4, 2))
	await wait_seconds(2.0)
	assert_ne(walker.anchor, Vector2i(1, 3), "the walker moved")
	assert_eq(Footprint.distance(walker.anchor, walker.size(), target.anchor, target.size()), 1)
	assert_lt(target.health.count, 6)


func test_ally_tap_selects_instead_of_attacking() -> void:
	_tap(Vector2i(1, 1))
	_tap(Vector2i(1, 3))
	await wait_process_frames(1)
	assert_eq(sandbox.state.unit(2).health.count, 2)
	assert_eq(controller._selected, sandbox.state.unit(2))


func test_preview_wording() -> void:
	var p := DamagePreview.new()
	p.normal = DamageBreakdown.new()
	p.normal.amount = 65
	p.critical = DamageBreakdown.new()
	p.critical.amount = 97
	p.kills_normal = 5
	p.kills_critical = 8
	p.target_count = 8
	p.crit_chance = 20
	assert_eq(SandboxHud.describe_preview(p), "65 dmg, kills 5 of 8 | crit 20 %: 97 dmg, kills 8")
	p.crit_chance = 0
	assert_eq(SandboxHud.describe_preview(p), "65 dmg, kills 5 of 8")
	p.crit_chance = 100
	assert_eq(SandboxHud.describe_preview(p), "crit 100 %: 97 dmg, kills 8")
