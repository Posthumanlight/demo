extends GutTest
## Units, armies, resources and talents as small pictures (docs/ui/match-screen.md §3).

var _rules := AdventureRules.load_default()
var _picture := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))


func _visuals(portrait: Texture2D) -> UnitVisualCatalog:
	var visual := UnitVisualDef.new()
	visual.unit_id = &"magi_noviate"
	visual.portrait = portrait
	return UnitVisualCatalog.from_defs([visual]).value


func _pictures(root: Node) -> Array:
	return root.find_children("*", "TextureRect", true, false).map(func(rect: TextureRect) -> Texture2D: return rect.texture)


func test_badge_shows_picture_and_number() -> void:
	var badge: Control = add_child_autofree(UnitBadge.create(_rules.unit(&"magi_noviate"), _visuals(_picture), 12))
	assert_eq(_pictures(badge), [_picture])
	assert_eq(UiDriver.text_of(badge), "12")
	badge = add_child_autofree(UnitBadge.create(_rules.unit(&"magi_synesis"), _visuals(_picture), 3))
	assert_eq(_pictures(badge), [_picture], "an upgrade without a picture of its own looks like its base")


func test_badge_falls_back_to_initials() -> void:
	var badge: Control = add_child_autofree(UnitBadge.create(_rules.unit(&"magi_noviate"), _visuals(null), 12))
	assert_eq(UiDriver.text_of(badge), "MN\n12")
	badge = add_child_autofree(UnitBadge.create(_rules.unit(&"assassin"), null, 0))
	assert_eq(UiDriver.text_of(badge), "AS", "no number for nobody")


func test_an_army_has_seven_places() -> void:
	var army := HeroArmy.new()
	army.add(&"assassin", 12)
	army.add(&"katafractes", 3)
	var row: ArmyRow = add_child_autofree(ArmyRow.new())
	row.show_army(army, _rules, null)
	assert_eq(row.get_child_count(), 7)
	assert_eq(UiDriver.text_of(row), "AS\n12\nKA\n3")
	army.add(&"assassin", 1)
	row.show_army(army, _rules, null)
	assert_eq(row.get_child_count(), 7)
	assert_string_contains(UiDriver.text_of(row), "13")


func test_resource_chip() -> void:
	var chip: ResourceChip = add_child_autofree(ResourceChip.create(_rules.resource(&"metals")))
	chip.set_amount(12)
	assert_eq(UiDriver.text_of(chip), "Metals\n12")
	var normal := chip.amount_color()
	chip.set_amount(12, false)
	assert_ne(chip.amount_color(), normal, "too much is marked")


## A talent has its own picture and colour, or those of what it needs first.
func test_talent_icons() -> void:
	var icons := TalentIcons.new()
	icons.icons = {&"logistics_1": _picture}
	icons.colors = {&"logistics_1": Color.RED}
	for id: StringName in [&"logistics_1", &"logistics_3", &"forced_march"]:
		assert_eq(icons.icon_for(_rules.talent(id), _rules), _picture, id)
		assert_eq(icons.color_for(_rules.talent(id), _rules), Color.RED, id)
	assert_null(icons.icon_for(_rules.talent(&"learning_1"), _rules))
	assert_eq(icons.color_for(_rules.talent(&"learning_1"), _rules), TalentIcons.FALLBACK_COLOR)
	var shipped: TalentIcons = load(TalentIcons.PATH)
	for id in _rules.talent_ids():
		assert_ne(shipped.color_for(_rules.talent(id), _rules), TalentIcons.FALLBACK_COLOR, "%s has a colour" % id)
