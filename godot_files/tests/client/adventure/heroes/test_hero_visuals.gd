extends GutTest
## How the shipped heroes look (docs/strategic design/heroes.md §2).

var _rules := AdventureRules.load_default()


func test_every_hero_has_a_visual() -> void:
	var catalog := HeroVisualCatalog.load_default()
	assert_eq(catalog.ids(), _rules.hero_ids())
	for id in _rules.hero_ids():
		var figure := catalog.visual_for(id).figure
		assert_not_null(figure.scene, id)
		assert_eq(figure.height, WorldScale.HERO_HEIGHT, "%s is as high as the map's scale says" % id)
		for action: StringName in [UnitAction.IDLE, UnitAction.MOVE]:
			assert_not_null(UnitAction.lookup(figure.clips, action), "%s can %s" % [id, action])
	assert_null(catalog.visual_for(&"nobody"))


func test_two_visuals_for_a_hero_are_an_error() -> void:
	var one := HeroVisualDef.new()
	one.hero_id = &"aurelia"
	assert_eq(HeroVisualCatalog.from_defs([one, one.duplicate()]).errors, PackedStringArray(["two hero visuals for 'aurelia'"]))


## The map's heroes and the battle's units get their figures in one place.
func test_figure_without_a_visual_is_a_block() -> void:
	var block: UnitFigure = autofree(FigureFactory.figure(null, 1, Color.RED))
	assert_is(block, BlockFigure)
	var model: UnitFigure = autofree(FigureFactory.figure(HeroVisualCatalog.load_default().visual_for(&"aurelia").figure, 1,
			Color.RED))
	assert_is(model, ModelFigure)
