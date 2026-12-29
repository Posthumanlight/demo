extends GutTest
## The windows that open when a hero arrives somewhere (docs/ui/match-screen.md §4).

## Opened by the game itself, not by an object's data.
const BY_CODE: Array[StringName] = [&"guard", &"heroes_met", &"kingdom", &"talents"]

var _rules := AdventureRules.load_default()
var _screens: InteractionScreens
var _fixture: OptionsFixture
var _context: InteractionContext


func before_each() -> void:
	# Anew for every test: some put other windows in.
	_screens = InteractionScreens.load_default()
	_fixture = OptionsFixture.new()
	_fixture.install(get_tree())
	_context = InteractionContext.new()
	_context.state = MatchFixtures.state(_rules)
	_context.player = 1
	_context.hero_id = 1


func after_each() -> void:
	_fixture.restore()
	await wait_process_frames(1)


func _open(screen: StringName) -> InteractionScreen:
	var opened := _screens.open(self, screen, _context)
	autofree(opened)
	await wait_process_frames(2)
	return opened


func test_every_screen_in_the_data_has_a_def() -> void:
	var wanted: Array[StringName] = BY_CODE.duplicate()
	for id in _rules.object_ids():
		for effect in _rules.object_def(id).on_visit:
			if effect is OpenScreenEffect:
				wanted.append((effect as OpenScreenEffect).screen)
	for screen in wanted:
		assert_not_null(_screens.def_of(screen), screen)
	assert_eq(_screens.ids().size(), wanted.size(), "and no window nobody opens")


func test_a_chest_has_its_name() -> void:
	_context.object_id = MatchFixtures.CHEST
	assert_string_contains(UiDriver.text_of(await _open(&"chest")), "Treasure chest")


func test_a_guard_names_its_army() -> void:
	_context.guard_id = MatchFixtures.GUARD
	ArmyFixtures.set_army(_context.state.map.guards[0], [[&"assassin", 12]])
	var text := UiDriver.text_of(await _open(&"guard"))
	assert_string_contains(text, "Aurelia meets Assassin x12 (strength 300).")


func test_training_tells_what_was_gained() -> void:
	_context.experience = 500
	assert_string_contains(UiDriver.text_of(await _open(&"training_ground")), "Aurelia gains 500 experience.")
	_context.experience = 0
	assert_string_contains(UiDriver.text_of(await _open(&"training_ground")), "Aurelia gains nothing.")


func test_talents_are_listed() -> void:
	assert_string_contains(UiDriver.text_of(await _open(&"talents")), "Known: none")
	_context.state.hero(1).learn(&"logistics_1")
	_context.state.hero(1).learn(&"learning_1")
	var text := UiDriver.text_of(await _open(&"talents"))
	assert_string_contains(text, "Aurelia, level 1")
	assert_string_contains(text, "Known: %s, %s" % [_rules.talent(&"logistics_1").display_name,
			_rules.talent(&"learning_1").display_name])


func test_what_a_place_offers() -> void:
	_context.object_id = MatchFixtures.MARKET
	assert_is(_context.offer(TradeEffect), TradeEffect)
	assert_null(_context.offer(HireEffect))
	_context.object_id = 0
	assert_null(_context.offer(TradeEffect))


func test_meeting_names_the_other_hero() -> void:
	_context.other_id = 2
	var text := UiDriver.text_of(await _open(&"heroes_met"))
	assert_string_contains(text, "Cassian")
	assert_string_contains(text, "player 2")


## Everything a window can need, at the place it belongs to: a hero with a full army that knows a lot and may learn more.
func _use_all_of_it(id: StringName) -> void:
	_context.state = MatchFixtures.state_on(SiteFixtures.map_with_camp(_rules), _rules)
	_context.object_id = {&"mercenary_camp": SiteFixtures.CAMP, &"chest": MatchFixtures.CHEST}.get(id, MatchFixtures.MARKET)
	_context.guard_id = MatchFixtures.GUARD
	_context.other_id = 2
	var hero := _context.hero()
	for talent: StringName in [&"logistics_1", &"logistics_2", &"commerce_1", &"diplomacy_1", &"diplomacy_2", &"learning_1"]:
		hero.learn(talent)
	hero.experience = _rules.hero_growth.thresholds[6]
	for i in 7:
		hero.army.stacks.append(ArmyStack.create(&"assassin", 99999))


func test_no_words_are_left_open() -> void:
	for id in _screens.ids():
		_use_all_of_it(id)
		var text := UiDriver.text_of(await _open(id))
		assert_false(text.contains("{"), "%s: %s" % [id, text])


func test_unknown_screen_gets_the_placeholder() -> void:
	_context.object_id = MatchFixtures.MARKET
	assert_string_contains(UiDriver.text_of(await _open(&"bazaar")), "Market")
	_context.object_id = 0
	assert_ne(UiDriver.text_of(await _open(&"bazaar")), "", "even without an object")


func test_a_real_scene_replaces_the_placeholder() -> void:
	var real := InteractionScreen.new()
	real.name = "RealMarket"
	var scene := PackedScene.new()
	scene.pack(real)
	real.free()
	var def := InteractionScreenDef.new()
	def.id = &"market"
	def.title = "Market"
	def.scene = scene
	_screens = InteractionScreens.from_defs([def]).value
	var opened := await _open(&"market")
	assert_true(String(opened.name).begins_with("RealMarket"))
	assert_eq(opened.context, _context)


func test_fits_the_smallest_canvas() -> void:
	await _assert_all_fit()


## Icons come as files of 128 x 128 (docs/art/strategic-map-graphics.md) and must not blow anything up.
func test_fits_with_pictures_of_every_resource() -> void:
	var picture := ImageTexture.create_from_image(Image.create(128, 128, false, Image.FORMAT_RGBA8))
	var before: Dictionary[MapMarkerStyle, Texture2D] = {}
	for id in _rules.resource_ids():
		var look := ResourceChip.look_of(id)
		before[look] = look.icon
		look.icon = picture
	await _assert_all_fit()
	for look in before:
		look.icon = before[look]


func _assert_all_fit() -> void:
	_fixture.options.set_ui_percent(150)
	get_window().size = Vector2i(1280, 720)
	for id in _screens.ids():
		_use_all_of_it(id)
		var opened := await _open(id)
		var frame := opened.frame().get_global_rect()
		assert_true(get_viewport().get_visible_rect().encloses(frame), "%s: %s" % [id, frame])
		for button: Button in UiDriver.buttons(opened):
			assert_gte(minf(button.size.x, button.size.y), 52.0, "%s: %s" % [id, button.text])
		opened.free()
	assert_gt(_screens.ids().size(), 8)
